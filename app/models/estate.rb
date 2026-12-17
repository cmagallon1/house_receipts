class Estate < ApplicationRecord
  has_many :contracts, dependent: :restrict_with_error

  has_one :address, dependent: :destroy

  belongs_to :user

  accepts_nested_attributes_for :address, update_only: true

  validates :address, :description, :price, presence: true

  validates :description, length: { minimum: 5, maximum: 2000 }, allow_blank: true

  validates :price, numericality: { greater_than: 0, less_than: 100_000_000 }, allow_blank: true

  normalizes :description, with: ->(value) { value.strip }
end
