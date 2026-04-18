class User < ApplicationRecord
  has_secure_password

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }

  # Called when a user first clicks "Enable 2FA"
  def generate_two_factor_secret!
    self.otp_secret = ROTP::Base32.random
    save!
  end

  # Verification logic
  def validate_otp(code)
    return false if otp_secret.blank?

    totp = ROTP::TOTP.new(otp_secret)
    # verify() returns the timestamp if successful, nil if fail
    # drift_behind: 30 allows for 30 seconds of clock desync
    timestamp = totp.verify(code, drift_behind: 30, after: last_otp_at)

    if timestamp
      update!(last_otp_at: timestamp)
      return true
    end

    false
  end

  # URI for Google Authenticator/Authy QR Codes
  def otp_provisioning_uri
    totp = ROTP::TOTP.new(otp_secret, issuer: "MyRailsApp")
    totp.provisioning_uri(email)
  end
end
