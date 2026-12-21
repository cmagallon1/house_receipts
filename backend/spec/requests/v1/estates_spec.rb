require "swagger_helper"

RSpec.describe "V1::Estates", type: :request do
  estate_attributes_schema = {
    type: :object,
    properties: {
      id: { type: :integer },
      price: { type: :string },
      description: { type: :string },
      address: {
        type: :object,
        properties: {
          street: { type: :string, example: "Av. Reforma 1" },
          city: { type: :string, example: "Ciudad de México" },
          postal_code: { type: :string, example: "06600" },
          country: { type: :string, example: "MX" }
        },
        required: %w[street city postal_code country]
      }
    },
    required: %w[id price description address]
  }
  estate_schema = {
    type: :object,
    properties: { estate: estate_attributes_schema },
    required: %w[estate]
  }
  estates_schema = {
    type: :object,
    properties: { estates: { type: :array, items: estate_attributes_schema }, pagy: { type: :object } },
    required: %w[estates pagy]
  }
  error_schema = { type: :object, properties: { errors: { type: :object, additionalProperties: { type: :array, items: { type: :string } } } }, required: %w[errors] }
  validation_errors_schema = error_schema

  let(:password) { Faker::Internet.password(min_length: 8) }
  let!(:user) { create(:user, password:) }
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

      let(:id) { 0 }

      run_test!
    end
  end

  shared_examples "an endpoint scoped to the user's estates" do
    response "404", "estate not found" do
      schema error_schema

      context "when the estate does not exist" do
        let(:id) { 0 }

        run_test!
      end

      context "when the estate belongs to another user" do
        let!(:estate) { create(:estate, user: other_user) }
        let(:id) { estate.id }

        it "does not expose or change it" do |example|
          expect { submit_request(example.metadata) }.not_to change { Estate.find_by(id: estate.id)&.attributes }
          assert_response_matches_metadata(example.metadata)
        end
      end
    end
  end

  path "/v1/estates" do
    get "Lists the user's estates" do
      tags "Estates"
      produces "application/json"

      response "200", "estates listed" do
        schema estates_schema

        context "when the user has estates" do
          let!(:estate) { create(:estate, user:) }

          before { create(:estate, user: other_user) }

          run_test! "returns only the user's estates" do |response|
            expect(response.parsed_body["estates"].pluck("id")).to eq([ estate.id ])
            expect(response.parsed_body["estates"].first["address"]).to include("street" => estate.address.street)
          end
        end

        context "when there are more estates than the page size" do
          before { create_list(:estate, 11, user:) }

          run_test! "returns the first page" do |response|
            expect(response.parsed_body["estates"].size).to eq(10)
            expect(response.parsed_body["pagy"]["next_url"]).to be_present
          end

          run_test! "returns the rest on the next page" do |first_page|
            first_page_ids = first_page.parsed_body["estates"].pluck("id")

            get first_page.parsed_body["pagy"]["next_url"]

            expect(response.parsed_body["estates"].pluck("id")).to eq(Estate.order(:id).ids - first_page_ids)
          end
        end
      end

      include_examples "an authenticated endpoint"
    end

    post "Creates an estate" do
      tags "Estates"
      consumes "application/json"
      produces "application/json"

      parameter name: :estate_params, in: :body, schema: {
        type: :object,
        properties: {
          estate: {
            type: :object,
            properties: {
              price: { type: :number, example: 1500.5 },
              description: { type: :string, example: "Two bedroom apartment" },
              address_attributes: {
                type: :object,
                properties: {
                  street: { type: :string, example: "Av. Reforma 1" },
                  city: { type: :string, example: "Ciudad de México" },
                  postal_code: { type: :string, example: "06600" },
                  country: { type: :string, example: "MX" }
                },
                required: %w[street city postal_code]
              }
            },
            required: %w[price description address_attributes]
          }
        },
        required: %w[estate]
      }

      let(:address_params) { attributes_for(:address) }
      let(:estate_params) { { estate: attributes_for(:estate).merge(address_attributes: address_params) } }

      response "201", "estate created" do
        schema estate_schema

        it "creates the estate for the user" do |example|
          expect { submit_request(example.metadata) }.to change { user.estates.count }.by(1)
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["estate"]).to include("description" => estate_params[:estate][:description])
        end

        it "records and shows the address" do |example|
          expect { submit_request(example.metadata) }.to change { Address.count }.by(1)
          expect(response.parsed_body["estate"]["address"]).to include("street" => address_params[:street], "postal_code" => address_params[:postal_code])
        end
      end

      response "422", "invalid estate" do
        schema validation_errors_schema

        let(:estate_params) { { estate: attributes_for(:estate, price: -1).merge(address_attributes: address_params) } }

        it "returns the validation errors" do |example|
          expect { submit_request(example.metadata) }.not_to change { Estate.count }
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["errors"]).to have_key("price")
        end

        context "when the price has more than 2 decimal places" do
          let(:estate_params) { { estate: attributes_for(:estate, price: 10.999).merge(address_attributes: address_params) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("price" => [ "must be a number with at most 2 decimal places" ])
          end
        end

        context "when the price is written in scientific notation" do
          let(:estate_params) { { estate: attributes_for(:estate, price: "1e3").merge(address_attributes: address_params) } }

          run_test! do |response|
            expect(response.parsed_body["errors"]).to eq("price" => [ "must be a number with at most 2 decimal places" ])
          end
        end

        context "when the address is invalid" do
          let(:address_params) { attributes_for(:address, postal_code: "123") }

          it "returns the address errors and creates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { [ Estate.count, Address.count ] }
            expect(response.parsed_body["errors"]).to have_key("address.postal_code")
          end
        end

        context "when the address properties are blank" do
          let(:address_params) { { street: "", city: "", postal_code: "" } }

          it "returns an error for each required address property and creates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { [ Estate.count, Address.count ] }
            expect(response.parsed_body["errors"]).to include("address.street", "address.city", "address.postal_code")
          end
        end
      end

      response "422", "address missing" do
        schema validation_errors_schema

        let(:estate_params) { { estate: attributes_for(:estate) } }

        it "returns the address error and creates nothing" do |example|
          expect { submit_request(example.metadata) }.not_to change { Estate.count }
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["errors"]).to eq("address" => [ "can't be blank" ])
        end
      end

      response "422", "address is not an object" do
        schema validation_errors_schema

        let(:estate_params) { { estate: attributes_for(:estate).merge(address_attributes: "not an object") } }

        it "returns the address error and creates nothing" do |example|
          expect { submit_request(example.metadata) }.not_to change { [ Estate.count, Address.count ] }
          expect(response.parsed_body["errors"]).to eq("address" => [ "can't be blank" ])
        end
      end

      response "400", "estate key missing or invalid characters" do
        schema error_schema

        context "when the estate key is missing" do
          let(:estate_params) { {} }

          run_test!
        end

        context "when the description contains a null byte" do
          let(:estate_params) { { estate: attributes_for(:estate, description: "#{Faker::Lorem.sentence}\u0000").merge(address_attributes: address_params) } }

          it "rejects the request without creating an estate" do |example|
            expect { submit_request(example.metadata) }.not_to change { Estate.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "Request contains invalid characters" ])
          end
        end
      end

      include_examples "an authenticated endpoint"
    end
  end

  path "/v1/estates/{id}" do
    parameter name: :id, in: :path, type: :integer, example: 1

    get "Shows an estate" do
      tags "Estates"
      produces "application/json"

      response "200", "estate found" do
        schema estate_schema

        let!(:other_estate) { create(:estate, user:) }
        let(:estate) { create(:estate, user:) }
        let(:id) { estate.id }

        run_test! "returns the requested estate" do |response|
          expect(response.parsed_body["estate"]["id"]).to eq(estate.id)
          expect(response.parsed_body["estate"]["address"]).to include("city" => estate.address.city, "postal_code" => estate.address.postal_code)
        end
      end

      include_examples "an endpoint scoped to the user's estates"

      include_examples "an authenticated endpoint"
    end

    patch "Updates an estate" do
      tags "Estates"
      consumes "application/json"
      produces "application/json"

      parameter name: :estate_params, in: :body, schema: {
        type: :object,
        properties: {
          estate: {
            type: :object,
            properties: {
              price: { type: :number, example: 1800 },
              description: { type: :string, example: "Renovated apartment" },
              address_attributes: {
                type: :object,
                properties: {
                  street: { type: :string, example: "Av. Reforma 1" },
                  city: { type: :string, example: "Ciudad de México" },
                  postal_code: { type: :string, example: "06600" },
                  country: { type: :string, example: "MX" }
                }
              }
            }
          }
        },
        required: %w[estate]
      }

      let(:estate_params) { { estate: { description: Faker::Lorem.sentence } } }

      response "200", "estate updated" do
        schema estate_schema

        let!(:other_estate) { create(:estate, user:) }
        let(:estate) { create(:estate, user:) }
        let(:id) { estate.id }

        run_test! "updates the requested estate" do
          expect(estate.reload.description).to eq(estate_params[:estate][:description])
        end

        context "when the address is sent" do
          let(:new_address) { attributes_for(:address) }
          let(:estate_params) { { estate: { address_attributes: new_address } } }

          run_test! "updates the address" do |response|
            expect(estate.address.reload).to have_attributes(new_address.slice(:street, :city, :postal_code))
            expect(response.parsed_body["estate"]["address"]).to include("street" => new_address[:street])
          end
        end

        context "when only part of the address is sent" do
          let(:estate_params) { { estate: { address_attributes: { city: Faker::Address.city } } } }

          run_test! "keeps the other address fields" do
            expect(estate.address.reload).to have_attributes(city: estate_params[:estate][:address_attributes][:city], street: estate.address.street)
          end
        end
      end

      response "422", "invalid estate" do
        schema validation_errors_schema

        let(:estate) { create(:estate, user:) }
        let(:id) { estate.id }
        let(:estate_params) { { estate: { price: -1 } } }

        it "returns the validation errors" do |example|
          expect { submit_request(example.metadata) }.not_to change { estate.reload.price }
          assert_response_matches_metadata(example.metadata)
          expect(response.parsed_body["errors"]).to have_key("price")
        end

        context "when the address is invalid" do
          let(:estate_params) { { estate: { description: Faker::Lorem.sentence, address_attributes: { postal_code: "123" } } } }

          it "returns the address errors and updates nothing" do |example|
            expect { submit_request(example.metadata) }.not_to change { [ estate.reload.description, estate.address.reload.postal_code ] }
            expect(response.parsed_body["errors"]).to have_key("address.postal_code")
          end
        end
      end

      response "400", "estate key missing or invalid characters" do
        schema error_schema

        let(:estate) { create(:estate, user:) }
        let(:id) { estate.id }

        context "when the estate key is missing" do
          let(:estate_params) { {} }

          run_test!
        end

        context "when the description contains a null byte" do
          let(:estate_params) { { estate: { description: "#{Faker::Lorem.sentence}\u0000" } } }

          it "rejects the request without updating the estate" do |example|
            expect { submit_request(example.metadata) }.not_to change { estate.reload.attributes }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "Request contains invalid characters" ])
          end
        end
      end

      include_examples "an endpoint scoped to the user's estates"

      include_examples "an authenticated endpoint"
    end

    delete "Deletes an estate" do
      tags "Estates"
      consumes "application/json"
      produces "application/json"

      response "204", "estate deleted" do
        let!(:estate) { create(:estate, user:) }
        let(:id) { estate.id }

        it "deletes the estate" do |example|
          expect { submit_request(example.metadata) }.to change { Estate.count }.by(-1)
          assert_response_matches_metadata(example.metadata)
        end
      end

      include_examples "an endpoint scoped to the user's estates"

      response "422", "estate has contracts" do
        schema validation_errors_schema

        let(:estate) { create(:estate, user:) }
        let(:id) { estate.id }

        before { create(:contract, estate:) }

        it "does not delete it" do |example|
          expect { submit_request(example.metadata) }.not_to change { Estate.count }
          assert_response_matches_metadata(example.metadata)
        end
      end

      include_examples "an authenticated endpoint"
    end
  end
end
