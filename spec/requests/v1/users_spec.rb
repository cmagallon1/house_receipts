require "rails_helper"

RSpec.describe V1::UsersController, type: :request do
  describe "POST /v1/users" do
    context "with application/json media type" do
      context 'with valid user params' do
        let(:user_params) { { user: { name: "john", email_address: "JOHN@gmail.com", password: "password123" } } }

        it 'process sign up request properly' do
          expect { post "/v1/users", params: user_params, as: :json }.to change { User.count }.by(1)
          expect(response).to have_http_status(:created)
          expect(response.cookies["_house_receipts_session"]).to be_present
          expect(response.parsed_body).to eq(
            "user" => {
              "id" => User.last.id,
              "name" => "john",
              "email_address" => "john@gmail.com"
            }
          )
        end

        context 'when the password does not met the required criteria' do
          let(:user_params) { { user: { name: "john", email_address: "JOHN@gmail.com", password: "pass3" } } }

          it 'returns password error' do
            post "/v1/users", params: user_params, as: :json

            expect(response.parsed_body['errors']).to eq({ "password" => [ "is too short (minimum is 8 characters)" ] })
          end
        end

        context 'when the email is duplicated' do
          let(:user_params) { { user: { name: "john", email_address: "JOHN@gmail.com", password: "password123" } } }

          it 'returns email duplicate error' do
            create(:user, email_address: "john@gmail.com")
            post "/v1/users", params: user_params, as: :json

            expect(response.parsed_body['errors']).to eq({ "email_address" => [ "has already been taken" ] })
          end
        end
      end

      context 'with invalid user params' do
        context 'when the name is blank' do
          let(:user_params) { { user: { name: "", email_address: "john@gmail.com", password: "password123" } } }

          it 'returns name error' do
            expect { post "/v1/users", params: user_params, as: :json }.not_to change { User.count }
            expect(response).to have_http_status(:unprocessable_entity)
            expect(response.cookies["_house_receipts_session"]).to be_blank
            expect(response.parsed_body['errors']).to eq({ "name" => [ "can't be blank" ] })
          end
        end

        context 'when the email format is invalid' do
          let(:user_params) { { user: { name: "john", email_address: "not-an-email", password: "password123" } } }

          it 'returns email format error' do
            expect { post "/v1/users", params: user_params, as: :json }.not_to change { User.count }
            expect(response).to have_http_status(:unprocessable_entity)
            expect(response.parsed_body['errors']).to eq({ "email_address" => [ "is invalid" ] })
          end
        end

        context 'when the password is blank' do
          let(:user_params) { { user: { name: "john", email_address: "john@gmail.com", password: "" } } }

          it 'returns password error' do
            expect { post "/v1/users", params: user_params, as: :json }.not_to change { User.count }
            expect(response).to have_http_status(:unprocessable_entity)
            expect(response.parsed_body['errors']).to eq({ "password" => [ "can't be blank" ] })
          end
        end

        context 'when the user key is missing' do
          it 'returns bad_request error' do
            post "/v1/users", params: {}, as: :json

            expect(response).to have_http_status(:bad_request)
          end
        end
      end
    end

    context 'without application json media type' do
      it 'returns unsupported_media_type error' do
        post "/v1/users", params: { user: { name: "My Widget", email_address: "cesar9mv@gmail.com", password: "password123" } }
        expect(response.status).to eq(415)
      end
    end
  end
end
