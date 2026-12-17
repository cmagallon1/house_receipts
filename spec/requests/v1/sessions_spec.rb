require "swagger_helper"

RSpec.describe "V1::Sessions", type: :request do
  path "/v1/session" do
    post "Signs in a user" do
      tags "Sessions"
      consumes "application/json"
      produces "application/json"

      parameter name: :user_params, in: :body, schema: {
        type: :object,
        properties: {
          user: {
            type: :object,
            properties: {
              email_address: { type: :string, example: "john@gmail.com" },
              password: { type: :string, example: "password123" }
            },
            required: %w[email_address password]
          }
        },
        required: %w[user]
      }

      response "201", "user signed in" do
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

        let!(:user) { create(:user, name: "john", email_address: "john@gmail.com", password: "password123") }
        let(:user_params) { { user: { email_address: "JOHN@gmail.com", password: "password123" } } }

        it "process sign in request properly" do |example|
          expect { submit_request(example.metadata) }.to change { user.sessions.count }.by(1)
          assert_response_matches_metadata(example.metadata)
          expect(response.cookies["session_id"]).to be_present
          expect(user.sessions.last).to have_attributes(ip_address: "127.0.0.1")
          expect(response.parsed_body).to eq(
            "user" => { "id" => user.id, "name" => "john", "email_address" => "john@gmail.com" }
          )
        end
      end

      response "401", "invalid credentials" do
        schema type: :object,
               properties: { errors: { type: :object, additionalProperties: { type: :array, items: { type: :string } } } },
               required: %w[errors]

        before { create(:user, email_address: "john@gmail.com", password: "password123") }

        context "when the password is wrong" do
          let(:user_params) { { user: { email_address: "john@gmail.com", password: "wrong-password" } } }

          it "returns invalid credentials error" do |example|
            expect { submit_request(example.metadata) }.not_to change { Session.count }
            assert_response_matches_metadata(example.metadata)
            expect(response.cookies["session_id"]).to be_blank
            expect(response.parsed_body["errors"]).to eq({ "base" => [ "Invalid email address or password" ] })
          end
        end

        context "when the email does not exist" do
          let(:user_params) { { user: { email_address: "other@gmail.com", password: "password123" } } }

          it "returns invalid credentials error" do |example|
            expect { submit_request(example.metadata) }.not_to change { Session.count }
            expect(response.parsed_body["errors"]).to eq({ "base" => [ "Invalid email address or password" ] })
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
            { user: { email_address: Faker::Internet.email.sub("@", "\u0000@"), password: Faker::Internet.password } }
          end

          run_test! "rejects the request" do |response|
            expect(response.parsed_body["errors"]).to eq("base" => [ "Request contains invalid characters" ])
          end
        end
      end

      response "415", "unsupported media type" do
        let(:user_params) { nil }

        it "returns unsupported_media_type error" do
          post "/v1/session", params: { user: { email_address: "john@gmail.com", password: "password123" } }
          expect(response.status).to eq(415)
        end
      end
    end

    delete "Signs out a user" do
      tags "Sessions"
      consumes "application/json"

      response "204", "user signed out" do
        let!(:user) { create(:user, email_address: "john@gmail.com", password: "password123") }

        before do
          post "/v1/session",
               params: { user: { email_address: "john@gmail.com", password: "password123" } }.to_json,
               headers: { "CONTENT_TYPE" => "application/json" }
        end

        it "destroys the session" do |example|
          expect { submit_request(example.metadata) }.to change { user.sessions.count }.by(-1)
          assert_response_matches_metadata(example.metadata)
          expect(response.cookies["session_id"]).to be_blank
        end
      end

      response "401", "not authenticated" do
        run_test!
      end
    end
  end
end
