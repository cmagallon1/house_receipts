require "swagger_helper"

RSpec.describe "V1::Receipts", type: :request do
  receipt_attributes_schema = {
    type: :object,
    properties: {
      id: { type: :integer },
      expedition_date: { type: :string, format: :date },
      amount: { type: :string },
      amount_in_words: { type: :string },
      notes: { type: :string }
    },
    required: %w[id expedition_date amount amount_in_words notes]
  }
  receipt_schema = {
    type: :object,
    properties: { receipt: receipt_attributes_schema },
    required: %w[receipt]
  }
  receipts_schema = {
    type: :object,
    properties: { receipts: { type: :array, items: receipt_attributes_schema }, pagy: { type: :object } },
    required: %w[receipts pagy]
  }
  error_schema = { type: :object, properties: { errors: { type: :object, additionalProperties: { type: :array, items: { type: :string } } } }, required: %w[errors] }
  receipt_properties_schema = {
    expedition_date: { type: :string, format: :date, example: "2027-01-05" },
    amount: { type: :number, example: 1250.5 },
    notes: { type: :string, example: "January rent" }
  }

  let(:password) { Faker::Internet.password(min_length: 8) }
  let!(:user) { create(:user, password:) }
  let(:estate) { create(:estate, user:) }
  let(:contract) { create(:contract, estate:) }
  let(:contract_id) { contract.id }
  let(:other_user) { create(:user) }

  before do |example|
    next if example.metadata[:unauthenticated]

    post "/v1/session",
         params: { user: { email_address: user.email_address, password: } }.to_json,
         headers: { "CONTENT_TYPE" => "application/json" }
  end

  shared_examples "an authenticated endpoint" do
    response "401", "not authenticated", unauthenticated: true do
      schema error_schema

      let(:contract_id) { 0 }
      let(:id) { 0 }

      run_test!
    end
  end

  shared_examples "an endpoint scoped to the user's contracts" do
    response "404", "contract not found" do
      schema error_schema

      context "when the contract does not exist" do
        let(:contract_id) { 0 }

        run_test! do |response|
          expect(response.parsed_body["errors"]).to eq("base" => [ "Contract not found" ])
        end
      end

      context "when the contract belongs to another user" do
        let(:contract) { create(:contract, estate: create(:estate, user: other_user)) }

        it "does not expose or change its receipts" do |example|
          expect { submit_request(example.metadata) }.not_to change { Receipt.count }
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["errors"]).to eq("base" => [ "Contract not found" ])
        end
      end
    end
  end

  shared_examples "an endpoint scoped to the user's receipts" do
    response "404", "receipt not found" do
      schema error_schema

      context "when the receipt does not exist" do
        let(:id) { 0 }

        run_test! do |response|
          expect(response.parsed_body["errors"]).to eq("base" => [ "Receipt not found" ])
        end
      end

      context "when the receipt belongs to another user" do
        let(:contract) { create(:contract, estate: create(:estate, user: other_user)) }

        it "does not expose or change it" do |example|
          expect { submit_request(example.metadata) }.not_to change { Receipt.find_by(id: receipt.id)&.attributes }
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["errors"]).to eq("base" => [ "Receipt not found" ])
        end
      end
    end
  end

  path "/v1/contracts/{contract_id}/receipts" do
    parameter name: :contract_id, in: :path, type: :integer, example: 1

    get "Lists the contract's receipts" do
      tags "Receipts"
      produces "application/json"

      parameter name: :limit, in: :query, type: :integer, required: false, example: 10,
                description: "Receipts per page. Defaults to 10, maximum 100"
      parameter name: :page, in: :query, type: :string, required: false, example: "WyIyMDI3LTAxLTAxIl0",
                description: "Cursor of the page to return, as given in `pagy.next_url`. Omit for the first page"

      response "200", "receipts listed" do
        schema receipts_schema

        context "when the contract has receipts" do
          let!(:receipt) { create(:receipt, contract:) }

          before { create(:receipt, contract: create(:contract, estate: create(:estate, user:))) }

          run_test! "returns only the contract's receipts" do |response|
            expect(response.parsed_body["receipts"].pluck("id")).to eq([ receipt.id ])
          end
        end

        context "when there are more receipts than the page size" do
          before { create_list(:receipt, 11, contract:) }

          run_test! "returns the first 10 by creation" do |response|
            expect(response.parsed_body["receipts"].pluck("id")).to eq(contract.receipts.order(:id).ids.first(10))
            expect(response.parsed_body["pagy"]["next_url"]).to be_present
          end

          run_test! "returns the last one on the next page" do |first_page|
            get first_page.parsed_body["pagy"]["next_url"]

            expect(response.parsed_body["receipts"].pluck("id")).to eq(contract.receipts.order(:id).ids.last(1))
          end
        end
      end

      include_examples "an endpoint scoped to the user's contracts"

      include_examples "an authenticated endpoint"
    end

    post "Creates a receipt" do
      tags "Receipts"
      consumes "application/json"
      produces "application/json"

      parameter name: :receipt_params, in: :body, schema: {
        type: :object,
        properties: {
          receipt: {
            type: :object,
            properties: receipt_properties_schema,
            required: %w[expedition_date amount]
          }
        },
        required: %w[receipt]
      }

      let(:receipt_params) { { receipt: attributes_for(:receipt) } }

      response "201", "receipt created" do
        schema receipt_schema

        it "creates the receipt for the contract" do |example|
          expect { submit_request(example.metadata) }.to change { contract.receipts.count }.by(1)
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["receipt"]).to include(
            "expedition_date" => receipt_params[:receipt][:expedition_date].to_s,
            "notes" => receipt_params[:receipt][:notes]
          )
        end

        context "when the amount has pesos and cents" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: 1250.5) } }

          run_test! "writes the amount in Spanish words" do |response|
            expect(response.parsed_body["receipt"]["amount_in_words"]).to eq("mil doscientos cincuenta pesos 50/100 M.N")
          end
        end

        context "when the amount is a single peso" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: 1) } }

          run_test! "writes the singular peso" do |response|
            expect(response.parsed_body["receipt"]["amount_in_words"]).to eq("un peso 00/100 M.N")
          end
        end

        context "when the amount is below one peso" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: 0.5) } }

          run_test! "writes zero pesos with the cents" do |response|
            expect(response.parsed_body["receipt"]["amount_in_words"]).to eq("cero pesos 50/100 M.N")
          end
        end

        context "when the amount is the highest allowed" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: "99999999.99") } }

          run_test! "stores the amount without rounding" do |response|
            expect(response.parsed_body["receipt"]["amount"]).to eq("99999999.99")
          end
        end

        context "when the notes are not sent" do
          let(:receipt_params) { { receipt: attributes_for(:receipt).except(:notes) } }

          run_test! "stores empty notes" do |response|
            expect(response.parsed_body["receipt"]["notes"]).to eq("")
          end
        end

        context "when the notes are null" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, notes: nil) } }

          run_test! "stores empty notes" do |response|
            expect(response.parsed_body["receipt"]["notes"]).to eq("")
          end
        end
      end

      response "422", "invalid receipt" do
        schema error_schema

        context "when the amount is missing" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: nil) } }

          it "returns the error and creates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { Receipt.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("amount" => [ "can't be blank" ])
          end
        end

        context "when the amount is zero" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: 0) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("amount" => [ "must be greater than 0" ])
          end
        end

        context "when the amount is negative" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: -1) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("amount" => [ "must be greater than 0" ])
          end
        end

        context "when the amount reaches 100 million" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: 100_000_000) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("amount" => [ "must be less than 100000000" ])
          end
        end

        context "when the amount is not a number" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: "abc") } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("amount" => [ "must be a number with at most 2 decimal places" ])
          end
        end

        context "when the amount has more than 2 decimal places" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: 10.999) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("amount" => [ "must be a number with at most 2 decimal places" ])
          end
        end

        context "when the amount is below one cent" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: 0.004) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("amount" => [ "must be a number with at most 2 decimal places" ])
          end
        end

        context "when the amount is written in scientific notation" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, amount: "1e3") } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("amount" => [ "must be a number with at most 2 decimal places" ])
          end
        end

        context "when the notes have a single character" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, notes: "a") } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to have_key("notes")
          end
        end

        context "when the notes are longer than 100000 characters" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, notes: "a" * 100_001) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to have_key("notes")
          end
        end

        context "when the expedition date is missing" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, expedition_date: nil) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("expedition_date" => [ "can't be blank" ])
          end
        end

        context "when the expedition date is not YYYY-MM-DD" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, expedition_date: "01/02/2027") } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("expedition_date" => [ "is not a valid date" ])
          end
        end

        context "when the expedition date does not exist in the calendar" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, expedition_date: "2027-02-31") } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("expedition_date" => [ "is not a valid date" ])
          end
        end

        context "when the expedition date is before 1900" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, expedition_date: Date.new(1899, 12, 31)) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("expedition_date" => [ "must be in a valid range" ])
          end
        end

        context "when the expedition date is after 2100" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, expedition_date: Date.new(2101)) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("expedition_date" => [ "must be in a valid range" ])
          end
        end
      end

      response "400", "receipt key missing or invalid characters" do
        schema error_schema

        context "when the receipt key is missing" do
          let(:receipt_params) { {} }

          run_test!
        end

        context "when the notes contain a null byte" do
          let(:receipt_params) { { receipt: attributes_for(:receipt, notes: "#{Faker::Lorem.sentence}\u0000") } }

          it "rejects the request without creating a receipt" do |example|
            expect { submit_request(example.metadata) }.not_to change { Receipt.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "Request contains invalid characters" ])
          end
        end
      end

      include_examples "an endpoint scoped to the user's contracts"

      include_examples "an authenticated endpoint"
    end
  end

  path "/v1/receipts/{id}" do
    parameter name: :id, in: :path, type: :integer, example: 1

    let(:receipt) { create(:receipt, contract:) }
    let(:id) { receipt.id }

    get "Shows a receipt" do
      tags "Receipts"
      produces "application/json"

      response "200", "receipt found" do
        schema receipt_schema

        run_test! "returns the requested receipt" do |response|
          expect(response.parsed_body["receipt"]).to eq(
            receipt.slice(:id, :expedition_date, :amount_in_words, :notes).as_json.merge("amount" => receipt.amount.to_s)
          )
        end

        context "when the receipt belongs to another of the user's contracts" do
          let(:receipt) { create(:receipt, contract: create(:contract, estate: create(:estate, user:))) }

          run_test! "returns the requested receipt" do |response|
            expect(response.parsed_body["receipt"]["id"]).to eq(receipt.id)
          end
        end
      end

      include_examples "an endpoint scoped to the user's receipts"

      include_examples "an authenticated endpoint"
    end

    patch "Updates a receipt" do
      tags "Receipts"
      consumes "application/json"
      produces "application/json"

      parameter name: :receipt_params, in: :body, schema: {
        type: :object,
        properties: {
          receipt: { type: :object, properties: receipt_properties_schema }
        },
        required: %w[receipt]
      }

      let(:receipt_params) { { receipt: { notes: Faker::Lorem.sentence } } }

      response "200", "receipt updated" do
        schema receipt_schema

        run_test! "updates the requested receipt" do
          expect(receipt.reload.notes).to eq(receipt_params[:receipt][:notes])
        end

        context "when the amount changes" do
          let(:receipt) { create(:receipt, contract:, amount: 100) }
          let(:receipt_params) { { receipt: { amount: 1250.5 } } }

          run_test! "writes the new amount in words" do |response|
            expect(receipt.reload.amount_in_words).to eq("mil doscientos cincuenta pesos 50/100 M.N")
            expect(response.parsed_body["receipt"]["amount_in_words"]).to eq(receipt.amount_in_words)
          end
        end

        context "when only the notes change" do
          it "keeps the amount in words" do |example|
            expect { submit_request(example.metadata) }.not_to change { receipt.reload.amount_in_words }
            assert_response_matches_metadata(example.metadata)
          end
        end

        context "when the notes are cleared" do
          let(:receipt_params) { { receipt: { notes: nil } } }

          run_test! "stores empty notes" do
            expect(receipt.reload.notes).to eq("")
          end
        end
      end

      response "422", "invalid receipt" do
        schema error_schema

        context "when the amount is zero" do
          let(:receipt_params) { { receipt: { amount: 0 } } }

          it "returns the error and updates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { receipt.reload.attributes }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("amount" => [ "must be greater than 0" ])
          end
        end

        context "when the expedition date is not YYYY-MM-DD" do
          let(:receipt_params) { { receipt: { expedition_date: "01/02/2027" } } }

          it "returns the error and updates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { receipt.reload.attributes }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("expedition_date" => [ "is not a valid date" ])
          end
        end

        context "when the notes have a single character" do
          let(:receipt_params) { { receipt: { notes: "a" } } }

          it "returns the error and updates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { receipt.reload.attributes }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to have_key("notes")
          end
        end
      end

      response "400", "receipt key missing or invalid characters" do
        schema error_schema

        context "when the receipt key is missing" do
          let(:receipt_params) { {} }

          run_test!
        end

        context "when the notes contain a null byte" do
          let(:receipt_params) { { receipt: { notes: "#{Faker::Lorem.sentence}\u0000" } } }

          it "rejects the request without updating the receipt" do |example|
            expect { submit_request(example.metadata) }.not_to change { receipt.reload.attributes }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "Request contains invalid characters" ])
          end
        end
      end

      include_examples "an endpoint scoped to the user's receipts"

      include_examples "an authenticated endpoint"
    end

    delete "Deletes a receipt" do
      tags "Receipts"
      consumes "application/json"
      produces "application/json"

      response "204", "receipt deleted" do
        let!(:receipt) { create(:receipt, contract:) }

        it "deletes the receipt" do |example|
          expect { submit_request(example.metadata) }.to change { Receipt.count }.by(-1)
          assert_response_matches_metadata(example.metadata)
        end
      end

      include_examples "an endpoint scoped to the user's receipts"

      include_examples "an authenticated endpoint"
    end
  end
end
