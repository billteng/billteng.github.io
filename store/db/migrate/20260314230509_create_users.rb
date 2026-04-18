class CreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :password_digest, null: false

      # 2FA Fields
      t.string :otp_secret
      t.boolean :otp_enabled, default: false, null: false
      t.integer :last_otp_at  # Tracks the last successful login timestamp
      t.text :opt_backup_codes, array: true, default: [] # Postgres array type

      t.timestamps
    end
    add_index :users, :email, unique: true
  end
end
