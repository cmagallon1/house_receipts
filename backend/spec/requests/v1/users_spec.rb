require "swagger_helper"

RSpec.describe "V1::Users", type: :request do
  path "/v1/users" do
    post "Signs up a user" do
      tags "Users"
      consumes "application/json"
      produces "application/json"

      parameter name: :user_params, in: :body, schema: {
        type: :object,
        properties: {
          user: {
            type: :object,
            properties: {
              name: { type: :string, example: "john" },
              email_address: { type: :string, example: "john@gmail.com" },
              password: { type: :string, example: "password123", minLength: 8 }
            },
            required: %w[name email_address password]
          }
        },
        required: %w[user]
      }

      response "201", "user created" do
        schema type: :object,
               properties: {
                 user: {
                   type: :object,
                   properties: {
                     id: { type: :integer },
                     name: { type: :string },
                     email_address: { type: :string }
                   },
                   required: %w[id name email_address]
                 }
               },
               required: %w[user]

        let(:user_params) { { user: { name: "john", email_address: "JOHN@gmail.com", password: "password123" } } }

        it "process sign up request properly" do |example|
          expect { submit_request(example.metadata) }.to change { User.count }.by(1)
          assert_response_matches_metadata(example.metadata)
          expect(response.cookies["session_id"]).to be_present
          expect(response.parsed_body).to eq(
            "user" => { "id" => User.last.id, "name" => "john", "email_address" => "john@gmail.com" }
          )
        end
      end

      response "422", "invalid params" do
        schema type: :object,
               properties: {
                 errors: { type: :object, additionalProperties: { type: :array, items: { type: :string } } }
               },
               required: %w[errors]

        context "when the password does not meet the required criteria" do
          let(:user_params) { { user: { name: "john", email_address: "JOHN@gmail.com", password: "pass3" } } }

          it "returns password error" do |example|
            submit_request(example.metadata)
            expect(response.parsed_body["errors"]).to eq({ "password" => [ "is too short (minimum is 8 characters)" ] })
          end
        end

        context "when the email is duplicated" do
          let(:user_params) { { user: { name: "john", email_address: "JOHN@gmail.com", password: "password123" } } }

          it "returns email duplicate error" do |example|
            create(:user, email_address: "john@gmail.com")
            submit_request(example.metadata)
            expect(response.parsed_body["errors"]).to eq({ "email_address" => [ "has already been taken" ] })
          end
        end

        context "when the name is blank" do
          let(:user_params) { { user: { name: "", email_address: "john@gmail.com", password: "password123" } } }

          it "returns name error" do |example|
            expect { submit_request(example.metadata) }.not_to change { User.count }
            expect(response).to have_http_status(:unprocessable_content)
            expect(response.cookies["session_id"]).to be_blank
            expect(response.parsed_body["errors"]).to eq({ "name" => [ "can't be blank" ] })
          end
        end

        context "when the email format is invalid" do
          let(:user_params) { { user: { name: "john", email_address: "not-an-email", password: "password123" } } }

          it "returns email format error" do |example|
            expect { submit_request(example.metadata) }.not_to change { User.count }
            expect(response).to have_http_status(:unprocessable_content)
            expect(response.parsed_body["errors"]).to eq({ "email_address" => [ "is invalid" ] })
          end
        end

        context "when the password is blank" do
          let(:user_params) { { user: { name: "john", email_address: "john@gmail.com", password: "" } } }

          it "returns password error" do |example|
            expect { submit_request(example.metadata) }.not_to change { User.count }
            expect(response).to have_http_status(:unprocessable_content)
            expect(response.parsed_body["errors"]).to eq({ "password" => [ "can't be blank" ] })
          end
        end
      end

      response "400", "user key missing or invalid characters" do
        schema type: :object,
               properties: { errors: { type: :object, additionalProperties: { type: :array, items: { type: :string } } } },
               required: %w[errors]

        context "when the user key is missing" do
          let(:user_params) { {} }

          run_test!
        end

        context "when the email contains a null byte" do
          let(:user_params) do
            { user: { name: Faker::Name.name, email_address: Faker::Internet.email.sub("@", "\u0000@"), password: Faker::Internet.password(min_length: 8) } }
          end

          it "rejects the request without creating a user" do |example|
            expect { submit_request(example.metadata) }.not_to change { User.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.parsed_body["errors"]).to eq("base" => [ "Request contains invalid characters" ])
          end
        end
      end

      response "415", "unsupported media type" do
        let(:user_params) { nil }

        it "returns unsupported_media_type error" do
          post "/v1/users", params: { user: { name: "My Widget", email_address: "cesar9mv@gmail.com", password: "password123" } }
          expect(response.status).to eq(415)
        end
      end
    end
  end
end
