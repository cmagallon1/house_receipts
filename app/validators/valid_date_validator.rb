class ValidDateValidator < ActiveModel::EachValidator
  DATE_RANGE = Date.new(1900)..Date.new(2100, 12, 31)

  VALID_RANGE_ERROR_MESSAGE = "must be in a valid range"

  def validate_each(record, attribute, value)
    raw_value = record.read_attribute_before_type_cast(attribute)

    if raw_value.blank?
      record.errors.add(attribute, :blank)
    elsif !valid_date_input?(raw_value, record.public_send(attribute))
      record.errors.add(attribute, "is not a valid date")
    elsif !DATE_RANGE.cover?(record.public_send(attribute))
      record.errors.add(attribute, VALID_RANGE_ERROR_MESSAGE)
    end
  end

  private

  def valid_date_input?(raw_value, value)
    return raw_value.match?(/\A\d{4}-\d{2}-\d{2}\z/) && value.present? if raw_value.is_a?(String)

    raw_value.is_a?(Date) || raw_value.acts_like?(:time)
  end
end
