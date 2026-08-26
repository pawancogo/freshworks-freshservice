# frozen_string_literal: true
module Software::SoftwareUsageCalculator
  def usage_percentage
    usage_days = get_usage_days
    count = usage_bit_count(usage_days)
    return 0 unless count > 0 && usage_days > 0
    ((count.to_f / usage_days) * Software::ApplicationConstants::USAGE_PERCENTAGE).to_i
  end

  private

  def usage_bit_count(usage_days)
    return 0 unless usage_data && usage_data > 0 && usage_days > 0
    usage_bits = ((usage_data & Software::ApplicationConstants::USAGE_MASK_CONSTANT).to_s(2))
    ((usage_bits.length < usage_days) ? usage_bits : usage_bits[-usage_days..]).count('1')
  end

  def get_usage_days
    return 0 unless first_used
    usage_days = (Time.zone.now.to_date - first_used.to_date).to_i + 1
    (usage_days >= Software::ApplicationConstants::USAGE_DAYS_COUNT) ? Software::ApplicationConstants::USAGE_DAYS_COUNT : usage_days
  end
end
