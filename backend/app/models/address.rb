class Address < ApplicationRecord
  belongs_to :estate

  validates :street, :city, :postal_code, presence: true

  # So far only mexico is supported
  enum :country, { MX: "MX" }, suffix: true, validate: true

  validates :street, :city, length: { minimum: 2, maximum: 255 }, allow_blank: true

  validates :postal_code, format: { with: /\A\d{5}\z/ }, allow_blank: true

  validates :estate_id, uniqueness: true

  normalizes :street, :city, :postal_code, with: ->(value) { value.strip }

  # TODO: In the future validate that address is only in mexico city
  # TODO: In the future validate that one address is not repeated in several estates
end
