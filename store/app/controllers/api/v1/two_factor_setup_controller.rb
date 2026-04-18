# app/controllers/api/v1/two_factor_setup_controller.rb
class Api::V1::TwoFactorSetupController < ApplicationController
  before_action :authenticate_user! # Your custom JWT auth guard

  # 1. Generate the secret and show the QR code URI
  def show
    current_user.generate_two_factor_secret!

    # The frontend uses this URI to generate a QR code image
    render json: {
      otp_secret: current_user.otp_secret,
      provisioning_uri: current_user.otp_provisioning_uri
    }
  end

  # 2. Confirm the code to officially "Enable" it
  def enable
    if current_user.validate_otp(params[:otp_code])
      current_user.update!(otp_enabled: true)
      render json: { message: "2FA enabled successfully" }
    else
      render json: { error: "Invalid code, 2FA not enabled" }, status: :unprocessable_entity
    end
  end
end
