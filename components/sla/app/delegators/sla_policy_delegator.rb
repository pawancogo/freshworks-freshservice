class SlaPolicyDelegator < BaseDelegator
  validate :valid_companies?

  def valid_companies?
    company_ids = conditions[:company_id]
    if company_ids
      invalid_company_ids = company_ids - Account.current.companies.where(id: company_ids).pluck(:id)
      if invalid_company_ids.present?
        errors.add(:company_ids, :invalid_list, list: invalid_company_ids.join(', '))
      end
    else
      errors.add(:company_ids, :blank) if conditions.empty?
    end
  end
end
