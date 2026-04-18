# app/controllers/api/v1/sessions_controller.rb
class Api::V1::SessionsController < ApplicationController
  # STEP 1: Login with Email/Password
  def create
    user = User.find_by(email: params[:email])

    if user&.authenticate(params[:password])
      if user.otp_enabled
        # Issue a temporary token that ONLY works for the 2FA endpoint
        pre_auth_token = JwtSessionService.encode({ user_id: user.id, pre_auth: true }, 5.minutes.from_now)
        render json: { mfa_required: true, pre_auth_token: pre_auth_token }, status: :ok
      else
        # 2FA is off, issue full access token immediately
        token = JwtSessionService.encode({ user_id: user.id })
        render json: { token: token, user: user_as_json(user) }, status: :ok
      end
    else
      render json: { error: "Invalid credentials" }, status: :unauthorized
    end
  end

  # STEP 2: Verify 6-digit Code
  def verify_2fa
    # Decode the temporary pre-auth token
    decoded = JwtSessionService.decode(params[:pre_auth_token])

    if decoded && decoded[:pre_auth]
      user = User.find(decoded[:user_id])

      if user.validate_otp(params[:otp_code])
        # Success! Issue the real long-lived access token
        token = JwtSessionService.encode({ user_id: user.id })
        render json: { token: token, user: user_as_json(user) }, status: :ok
      else
        render json: { error: "Invalid 2FA code" }, status: :unauthorized
      end
    else
      render json: { error: "Session expired or invalid" }, status: :unauthorized
    end
  end

  private

  def user_as_json(user)
    user.as_json(only: [ :id, :email, :otp_enabled ])
  end
end
