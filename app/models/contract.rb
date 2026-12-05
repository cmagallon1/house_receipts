class Contract < ApplicationRecord
  belongs_to :estate
  # The user is always the owner of the estate
  has_one :user, through: :estate

  validates :occupier_name, :start_date, :finish_date, presence: true

  validates :payment_day, numericality: { only_integer: true, in: 1..31 }

  enum :payment_method, {
    cash: "cash",
    spei: "spei",
    check: "check"
  }, suffix: true, validate: true

  validates :finish_date, comparison: { greater_than: :start_date }, if: -> { start_date && finish_date }

  validate :verify_contract_overlap

  private

  def verify_contract_overlap
    return unless estate_id && start_date && finish_date
    return unless start_date < finish_date # This means the dates are wrong, the start is greater than the end of the contract

    overlap = Contract
      .where(estate_id:)
      .where.not(id:)
      .where("daterange(start_date, finish_date, '[]') && daterange(?, ?, '[]')", start_date, finish_date)

    errors.add(:base, "There's already a contract for this property in those dates") if overlap.exists?
  end
end
