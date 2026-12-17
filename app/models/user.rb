class User < ApplicationRecord
  has_secure_password

  has_many :sessions, dependent: :destroy

  has_many :estates, dependent: :destroy

  has_many :contracts, through: :estates

  validates :name, :email_address, presence: true

  validates :name, length: { minimum: 2, maximum: 100 }, allow_blank: true

  validates :email_address, format: { with: URI::MailTo::EMAIL_REGEXP }, allow_blank: true

  validates :email_address, uniqueness: true, allow_blank: true

  # Allows further updates to the user without requiring the password
  validates :password, length: { minimum: 8 }, allow_nil: true

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  normalizes :name, with: ->(value) { value.strip }
end
