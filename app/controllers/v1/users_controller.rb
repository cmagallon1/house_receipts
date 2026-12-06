module V1
  class UsersController < ApplicationController
    def create
      user = User.new(user_params)

      if user.save
        reset_session
        session[:user_id] = user.id
        render json: { user: { id: user.id, name: user.name, email_address: user.email_address } }, status: :created
      else
        render json: { errors: user.errors }, status: :unprocessable_entity
      end
    end

    private

    def user_params
      params.expect(user: [ :name, :password, :email_address ])
    end
  end
end
