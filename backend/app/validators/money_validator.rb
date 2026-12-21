class MoneyValidator < ActiveModel::EachValidator
  # Optional sign (handled by the range checks), digits and at most 2 decimals. No exponent notation.
  FORMAT = /\A-?\d+(\.\d{1,2})?\z/

  # Keep in sync with a decimal column of precision: 10, scale: 2
  MAX = 100_000_000

  INVALID_FORMAT_ERROR_MESSAGE = "must be a number with at most 2 decimal places"

  def validate_each(record, attribute, value)
    raw_value = record.read_attribute_before_type_cast(attribute)
    raw_value = raw_value.to_s("F") if raw_value.is_a?(BigDecimal)

    if !raw_value.to_s.match?(FORMAT)
      record.errors.add(attribute, INVALID_FORMAT_ERROR_MESSAGE)
    elsif value <= 0
      record.errors.add(attribute, :greater_than, count: 0)
    elsif value >= MAX
      record.errors.add(attribute, :less_than, count: MAX)
    end
  end
end
