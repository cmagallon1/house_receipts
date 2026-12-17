class Contract < ApplicationRecord
  DATE_RANGE = Date.new(1900)..Date.new(2100, 12, 31)

  OVERLAP_ERROR_MESSAGE = "There's already a contract for this estate covering those dates"

  VALID_RANGE_ERROR_MESSAGE = "must be in a valid range"

  belongs_to :estate

  # The user is always the owner of the estate
  has_one :user, through: :estate

  validates :occupier_name, :payment_day, presence: true

  validates :occupier_name, length: { minimum: 2, maximum: 255 }, allow_blank: true

  validates :payment_day, numericality: { only_integer: true, in: 1..31 }, allow_blank: true

  validate :verify_dates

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

  def verify_dates
    %i[start_date finish_date].each do |attribute|
      raw_value = read_attribute_before_type_cast(attribute)

      if raw_value.blank?
        errors.add(attribute, :blank)
      elsif !valid_date_input?(raw_value, public_send(attribute))
        errors.add(attribute, "is not a valid date")
      elsif !DATE_RANGE.cover?(public_send(attribute))
        errors.add(attribute, VALID_RANGE_ERROR_MESSAGE)
      end
    end
  end

  def valid_date_input?(raw_value, value)
    return raw_value.match?(/\A\d{4}-\d{2}-\d{2}\z/) && value.present? if raw_value.is_a?(String)

    raw_value.is_a?(Date) || raw_value.acts_like?(:time)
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
