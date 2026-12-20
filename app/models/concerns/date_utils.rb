# NOTE: This will be the way a custom concern will be created to handle the date format validation
#
module DateUtils
  #   extend ActiveSupport::Concern
  #
  #   DATE_RANGE = Date.new(1900)..Date.new(2100, 12, 31)
  #
  #   VALID_RANGE_ERROR_MESSAGE = "must be in a valid range"
  #
  #   class_methods do
  #     def run_date_format_validations_for(*attributes)
  #       attributes.flatten.each do |attribute|
  #         validate { verify_format_of(attribute) }
  #       end
  #     end
  #   end
  #
  #   private
  #
  #   def verify_format_of(attribute)
  #     raw_value = read_attribute_before_type_cast(attribute)
  #
  #     if raw_value.blank?
  #       errors.add(attribute, :blank)
  #     elsif !valid_date_input?(raw_value, public_send(attribute))
  #       errors.add(attribute, "is not a valid date")
  #     elsif !DATE_RANGE.cover?(public_send(attribute))
  #       errors.add(attribute, VALID_RANGE_ERROR_MESSAGE)
  #     end
  #   end
  #
  #   def valid_date_input?(raw_value, value)
  #     return raw_value.match?(/\A\d{4}-\d{2}-\d{2}\z/) && value.present? if raw_value.is_a?(String)
  #
  #     raw_value.is_a?(Date) || raw_value.acts_like?(:time)
  #   end
end
