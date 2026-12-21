class V1::SessionsController < ApplicationController
  allow_unauthenticated_access only: [ :create ]

  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { render json: { errors: { base: [ "Try again later" ] } }, status: :too_many_requests }

  def create
    if (user = User.authenticate_by(session_params))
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
      render json: { errors: { base: [ "Invalid email address or password" ] } }, status: :unauthorized
    end
  end

  def destroy
    terminate_session
    head :no_content
  end

  private

  def session_params
    params.expect(user: [ :email_address, :password ])
  end
end
