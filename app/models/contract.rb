class Contract < ApplicationRecord
  OVERLAP_ERROR_MESSAGE = "There's already a contract for this estate covering those dates"

  has_many :receipts, dependent: :restrict_with_error

  belongs_to :estate

  # The user is always the owner of the estate
  has_one :user, through: :estate

  validates :occupier_name, :payment_day, presence: true

  validates :occupier_name, length: { minimum: 2, maximum: 255 }, allow_blank: true

  validates :payment_day, numericality: { only_integer: true, in: 1..31 }, allow_blank: true

  validates :start_date, :finish_date, valid_date: true

  validates :finish_date, comparison: { greater_than: :start_date }, if: :dates_valid?

  # Must run after all the other date validations
  validate :verify_contract_overlap, if: -> { dates_valid? && (start_date_changed? || finish_date_changed? || estate_id_changed?) }

  enum :payment_method, {
    cash: "cash",
    spei: "spei",
    check: "check"
  }, suffix: true, validate: true

  normalizes :occupier_name, with: ->(value) { value.strip }

  private

  def dates_valid?
    !errors.include?(:start_date) && !errors.include?(:finish_date)
  end

  def verify_contract_overlap
    return unless estate_id

    overlap = Contract
      .where(estate_id:)
      .where.not(id:)
      .where("daterange(start_date, finish_date, '[]') && daterange(?, ?, '[]')", start_date, finish_date)

    errors.add(:base, OVERLAP_ERROR_MESSAGE) if overlap.exists?
  end
end
