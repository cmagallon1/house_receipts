class V1::UsersController < ApplicationController
  allow_unauthenticated_access only: [ :create ]

  def create
    user = User.new(user_params)

    if user.save
      start_new_session_for user
      render json:
        {
          user: {
            id: user.id,
            name: user.name,
            email_address: user.email_address
          }
        },
        status: :created
    else
      render json: { errors: user.errors.messages }, status: :unprocessable_content
    end
  end

  private

  def user_params
    params.expect(user: [ :name, :password, :email_address ])
  end
end
