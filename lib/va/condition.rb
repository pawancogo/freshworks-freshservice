module Va::Condition

  CONDITION_COLUMNS = {
    'requested_catalog_items' => :item_id,
    'requested_catalog_categories' => :category_id
  }
  
  # DEFAULT_EVALUATE_ON = "ticket"
  def column_name
    CONDITION_COLUMNS.fetch(key, :id)
  end

end
RuleEngine::Condition.send :include, Va::Condition