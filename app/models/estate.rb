class Estate < ApplicationRecord
  has_many :contracts, dependent: :restrict_with_error
  has_one :address, dependent: :destroy
  accepts_nested_attributes_for :address, update_only: true

  belongs_to :user

  validates :address, presence: true
  validates :description, presence: true
  validates :price, presence: true, numericality: { greater_than: 0, less_than: 100_000_000 }
end
