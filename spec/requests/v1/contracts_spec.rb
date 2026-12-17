require "swagger_helper"

RSpec.describe "V1::Contracts", type: :request do
  contract_attributes_schema = {
    type: :object,
    properties: {
      id: { type: :integer },
      occupier_name: { type: :string },
      start_date: { type: :string, format: :date },
      finish_date: { type: :string, format: :date },
      payment_method: { type: :string, enum: %w[cash spei check] },
      payment_day: { type: :integer }
    },
    required: %w[id occupier_name start_date finish_date payment_method payment_day]
  }
  contract_schema = {
    type: :object,
    properties: { contract: contract_attributes_schema },
    required: %w[contract]
  }
  contracts_schema = {
    type: :object,
    properties: { contracts: { type: :array, items: contract_attributes_schema }, pagy: { type: :object } },
    required: %w[contracts pagy]
  }
  error_schema = { type: :object, properties: { errors: { type: :object, additionalProperties: { type: :array, items: { type: :string } } } }, required: %w[errors] }
  contract_properties_schema = {
    occupier_name: { type: :string, example: "Juan Pérez" },
    start_date: { type: :string, format: :date, example: "2027-01-01" },
    finish_date: { type: :string, format: :date, example: "2027-12-31" },
    payment_method: { type: :string, enum: %w[cash spei check], example: "spei" },
    payment_day: { type: :integer, example: 5 }
  }

  let(:password) { Faker::Internet.password(min_length: 8) }
  let!(:user) { create(:user, password:) }
  let(:estate) { create(:estate, user:) }
  let(:estate_id) { estate.id }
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

      let(:estate_id) { 0 }
      let(:id) { 0 }

      run_test!
    end
  end

  shared_examples "an endpoint scoped to the user's estates" do
    response "404", "estate not found" do
      schema error_schema

      context "when the estate does not exist" do
        let(:estate_id) { 0 }

        run_test! do |response|
          expect(response.parsed_body["errors"]).to eq("base" => [ "Estate not found" ])
        end
      end

      context "when the estate belongs to another user" do
        let(:estate_id) { create(:estate, user: other_user).id }

        it "does not expose or change its contracts" do |example|
          expect { submit_request(example.metadata) }.not_to change { Contract.count }
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["errors"]).to eq("base" => [ "Estate not found" ])
        end
      end
    end
  end

  shared_examples "an endpoint scoped to the estate's contracts" do
    response "404", "contract not found" do
      schema error_schema

      context "when the contract does not exist" do
        let(:id) { 0 }

        run_test! do |response|
          expect(response.parsed_body["errors"]).to eq("base" => [ "Contract not found" ])
        end
      end

      context "when the contract belongs to another estate" do
        let(:contract) { create(:contract, estate: create(:estate, user:)) }

        it "does not expose or change it" do |example|
          expect { submit_request(example.metadata) }.not_to change { Contract.find_by(id: contract.id)&.attributes }
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["errors"]).to eq("base" => [ "Contract not found" ])
        end
      end

      context "when the estate belongs to another user" do
        let(:estate) { create(:estate, user: other_user) }

        it "does not expose or change it" do |example|
          expect { submit_request(example.metadata) }.not_to change { Contract.find_by(id: contract.id)&.attributes }
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["errors"]).to eq("base" => [ "Estate not found" ])
        end
      end
    end
  end

  path "/v1/estates/{estate_id}/contracts" do
    parameter name: :estate_id, in: :path, type: :integer, example: 1

    get "Lists the estate's contracts" do
      tags "Contracts"
      produces "application/json"

      parameter name: :limit, in: :query, type: :integer, required: false, example: 10,
                description: "Contracts per page. Defaults to 10, maximum 100"
      parameter name: :page, in: :query, type: :string, required: false, example: "WyIyMDI3LTAxLTAxIl0",
                description: "Cursor of the page to return, as given in `pagy.next_url`. Omit for the first page"

      response "200", "contracts listed" do
        schema contracts_schema

        context "when the estate has contracts" do
          let!(:contract) { create(:contract, estate:) }

          before { create(:contract, estate: create(:estate, user:)) }

          run_test! "returns only the estate's contracts" do |response|
            expect(response.parsed_body["contracts"].pluck("id")).to eq([ contract.id ])
          end
        end

        context "when there are more contracts than the page size" do
          before do
            11.downto(1) do |n|
              create(:contract, estate:, start_date: n.months.from_now.to_date, finish_date: n.months.from_now.to_date + 1.week)
            end
          end

          run_test! "returns the 10 that start first" do |response|
            expect(response.parsed_body["contracts"].pluck("id")).to eq(estate.contracts.order(:start_date).ids.first(10))
            expect(response.parsed_body["pagy"]["next_url"]).to be_present
          end

          run_test! "returns the last to start on the next page" do |first_page|
            get first_page.parsed_body["pagy"]["next_url"]

            expect(response.parsed_body["contracts"].pluck("id")).to eq(estate.contracts.order(:start_date).ids.last(1))
          end
        end
      end

      include_examples "an endpoint scoped to the user's estates"

      include_examples "an authenticated endpoint"
    end

    post "Creates a contract" do
      tags "Contracts"
      consumes "application/json"
      produces "application/json"

      parameter name: :contract_params, in: :body, schema: {
        type: :object,
        properties: {
          contract: {
            type: :object,
            properties: contract_properties_schema,
            required: %w[occupier_name start_date finish_date payment_day]
          }
        },
        required: %w[contract]
      }

      let(:contract_params) { { contract: attributes_for(:contract, payment_method: "spei") } }

      response "201", "contract created" do
        schema contract_schema

        it "creates the contract for the estate" do |example|
          expect { submit_request(example.metadata) }.to change { estate.contracts.count }.by(1)
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["contract"]).to include(contract_params[:contract].as_json)
        end

        context "when another estate has a contract on those dates" do
          before { create(:contract, estate: create(:estate, user:)) }

          it "creates the contract" do |example|
            expect { submit_request(example.metadata) }.to change { estate.contracts.count }.by(1)
            assert_response_matches_metadata(example.metadata)
          end
        end
      end

      response "422", "invalid contract" do
        schema error_schema

        context "when it finishes before it starts" do
          let(:contract_params) { { contract: attributes_for(:contract, finish_date: 1.day.ago.to_date) } }

          it "returns the error and creates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { Contract.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to have_key("finish_date")
          end
        end

        context "when the dates overlap another contract" do
          before { create(:contract, estate:) }

          it "returns the error and creates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { Contract.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "There's already a contract for this estate covering those dates" ])
          end
        end

        context "when an overlapping contract is created concurrently" do
          before do
            create(:contract, estate:)
            allow_any_instance_of(Contract).to receive(:verify_contract_overlap)
          end

          it "returns the error and creates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { Contract.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "There's already a contract for this estate covering those dates" ])
          end
        end

        context "when it starts the day another finishes" do
          let!(:other_contract) { create(:contract, estate:) }
          let(:contract_params) do
            { contract: attributes_for(:contract, start_date: other_contract.finish_date, finish_date: other_contract.finish_date + 1.month) }
          end

          it "returns the error and creates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { Contract.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "There's already a contract for this estate covering those dates" ])
          end
        end

        context "when a date is missing" do
          let(:contract_params) { { contract: attributes_for(:contract, start_date: nil) } }

          before { create(:contract, estate:) }

          it "skips the overlap validation" do |example|
            expect { submit_request(example.metadata) }.not_to change { Contract.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("start_date" => [ "can't be blank" ])
          end
        end

        context "when a date is not YYYY-MM-DD" do
          let(:contract_params) { { contract: attributes_for(:contract, start_date: "01/02/2027") } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("start_date" => [ "is not a valid date" ])
          end
        end

        context "when a date is sent as a number" do
          let(:contract_params) { { contract: attributes_for(:contract, start_date: 20270101) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("start_date" => [ "is not a valid date" ])
          end
        end

        context "when a badly formatted start date would also overlap another contract" do
          let(:contract_params) { { contract: attributes_for(:contract, start_date: "01/04/2027", finish_date: "2027-05-01") } }

          before { create(:contract, estate:, start_date: "2027-03-01", finish_date: "2027-06-01") }

          run_test! "returns only the format error" do |response|
            expect(response.parsed_body["errors"]).to eq("start_date" => [ "is not a valid date" ])
          end
        end

        context "when a badly formatted finish date would also be before the start date" do
          let(:contract_params) { { contract: attributes_for(:contract, start_date: "2027-03-01", finish_date: "01/02/2027") } }

          run_test! "returns only the format error" do |response|
            expect(response.parsed_body["errors"]).to eq("finish_date" => [ "is not a valid date" ])
          end
        end

        context "when a badly formatted start date is also before 1900" do
          let(:contract_params) { { contract: attributes_for(:contract, start_date: "01/02/1800") } }

          run_test! "returns only the format error" do |response|
            expect(response.parsed_body["errors"]).to eq("start_date" => [ "is not a valid date" ])
          end
        end

        context "when a badly formatted finish date is also after 2100" do
          let(:contract_params) { { contract: attributes_for(:contract, finish_date: "01/02/2200") } }

          run_test! "returns only the format error" do |response|
            expect(response.parsed_body["errors"]).to eq("finish_date" => [ "is not a valid date" ])
          end
        end

        context "when a date does not exist in the calendar" do
          let(:contract_params) { { contract: attributes_for(:contract, start_date: "2027-02-31") } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("start_date" => [ "is not a valid date" ])
          end
        end

        context "when a date includes a time" do
          let(:contract_params) { { contract: attributes_for(:contract, start_date: "2027-01-01T10:00:00") } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("start_date" => [ "is not a valid date" ])
          end
        end

        context "when it starts before 1900" do
          let(:contract_params) { { contract: attributes_for(:contract, start_date: Date.new(1899, 12, 31)) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("start_date" => [ "must be in a valid range" ])
          end
        end

        context "when it finishes after 2100" do
          let(:contract_params) { { contract: attributes_for(:contract, finish_date: Date.new(2101)) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("finish_date" => [ "must be in a valid range" ])
          end
        end
      end

      response "400", "contract key missing or invalid characters" do
        schema error_schema

        context "when the contract key is missing" do
          let(:contract_params) { {} }

          run_test!
        end

        context "when the occupier name contains a null byte" do
          let(:contract_params) { { contract: attributes_for(:contract, occupier_name: "#{Faker::Name.name}\u0000") } }

          it "rejects the request without creating a contract" do |example|
            expect { submit_request(example.metadata) }.not_to change { Contract.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "Request contains invalid characters" ])
          end
        end
      end

      include_examples "an endpoint scoped to the user's estates"

      include_examples "an authenticated endpoint"
    end
  end

  path "/v1/estates/{estate_id}/contracts/{id}" do
    parameter name: :estate_id, in: :path, type: :integer, example: 1
    parameter name: :id, in: :path, type: :integer, example: 1

    let(:contract) { create(:contract, estate:) }
    let(:id) { contract.id }

    get "Shows a contract" do
      tags "Contracts"
      produces "application/json"

      response "200", "contract found" do
        schema contract_schema

        run_test! "returns the requested contract" do |response|
          expect(response.parsed_body["contract"]).to eq(
            contract.slice(:id, :occupier_name, :start_date, :finish_date, :payment_method, :payment_day).as_json
          )
        end
      end

      include_examples "an endpoint scoped to the estate's contracts"

      include_examples "an authenticated endpoint"
    end

    patch "Updates a contract" do
      tags "Contracts"
      consumes "application/json"
      produces "application/json"

      parameter name: :contract_params, in: :body, schema: {
        type: :object,
        properties: {
          contract: { type: :object, properties: contract_properties_schema }
        },
        required: %w[contract]
      }

      let(:contract_params) { { contract: { occupier_name: Faker::Name.name } } }

      response "200", "contract updated" do
        schema contract_schema

        run_test! "updates the requested contract" do
          expect(contract.reload.occupier_name).to eq(contract_params[:contract][:occupier_name])
        end

        context "when the payment day is sent" do
          let(:contract) { create(:contract, estate:, payment_day: 10) }
          let(:contract_params) { { contract: { payment_day: 20 } } }

          run_test! "updates the payment day" do |response|
            expect(contract.reload.payment_day).to eq(20)
            expect(response.parsed_body["contract"]["payment_day"]).to eq(20)
          end
        end

        context "when updated dates overlap its current ones" do
          let(:new_finish_date) { contract.finish_date + 1.month }
          let(:contract_params) { { contract: { finish_date: new_finish_date } } }

          run_test! "extends the contract" do
            expect(contract.reload.finish_date).to eq(new_finish_date)
          end
        end
      end

      response "422", "invalid contract" do
        schema error_schema

        context "when it finishes before it starts" do
          let(:contract_params) { { contract: { finish_date: contract.start_date - 1.day } } }

          it "returns the error and updates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { contract.reload.finish_date }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to have_key("finish_date")
          end
        end

        context "when the dates overlap another contract" do
          let(:other_contract) { create(:contract, :sequential, estate:) }
          let(:contract_params) { { contract: { start_date: other_contract.start_date, finish_date: other_contract.finish_date } } }

          it "returns the error and updates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { contract.reload.attributes }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "There's already a contract for this estate covering those dates" ])
          end
        end

        context "when an overlapping contract is updated concurrently" do
          let(:other_contract) { create(:contract, :sequential, estate:) }
          let(:contract_params) { { contract: { start_date: other_contract.start_date, finish_date: other_contract.finish_date } } }

          before { allow_any_instance_of(Contract).to receive(:verify_contract_overlap) }

          it "returns the error and updates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { contract.reload.attributes }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "There's already a contract for this estate covering those dates" ])
          end
        end
      end

      response "400", "contract key missing or invalid characters" do
        schema error_schema

        context "when the contract key is missing" do
          let(:contract_params) { {} }

          run_test!
        end

        context "when the occupier name contains a null byte" do
          let(:contract_params) { { contract: { occupier_name: "#{Faker::Name.name}\u0000" } } }

          it "rejects the request without updating the contract" do |example|
            expect { submit_request(example.metadata) }.not_to change { contract.reload.attributes }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "Request contains invalid characters" ])
          end
        end
      end

      include_examples "an endpoint scoped to the estate's contracts"

      include_examples "an authenticated endpoint"
    end

    delete "Deletes a contract" do
      tags "Contracts"
      consumes "application/json"
      produces "application/json"

      response "204", "contract deleted" do
        let!(:contract) { create(:contract, estate:) }

        it "deletes the contract" do |example|
          expect { submit_request(example.metadata) }.to change { Contract.count }.by(-1)
          assert_response_matches_metadata(example.metadata)
        end
      end

      include_examples "an endpoint scoped to the estate's contracts"

      include_examples "an authenticated endpoint"
    end
  end
end
