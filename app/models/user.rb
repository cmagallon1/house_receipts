class User < ApplicationRecord
  has_secure_password

  has_many :sessions, dependent: :destroy
  has_many :estates, dependent: :destroy
  has_many :contracts, through: :estates

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :name, presence: true
  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }

  # Allows further updates to the user without requiring the password
  validates :password, length: { minimum: 8 }, allow_nil: true
end
