class Sandbox::Transformer::ItemTransformer

  include Sandbox::Constants

  def transform_diff_creation_data(diff_hash, model_class)
    catalog_item_data = diff_hash[CATALOG_ITEM_SYMBOL.to_s]
    return if catalog_item_data.blank?
    catalog_item_data.each do |operation, data|
      next unless operation.eql?(OPERATION_MODIFIED)
      data.each do |file_name, changes|
        changes[:prod_data][:description] = modify_description(changes[:prod_data][:description])
        changes[:ancestor_data][:description] = modify_description(changes[:ancestor_data][:description])
        changes[:sandbox_data][:description] = modify_description(changes[:sandbox_data][:description])
      end
    end
  end

  private

  def modify_description(description)
    description.gsub!(CATALOG_ITEM_OLD_DESCRIPTION_PATTERN,CATALOG_ITEM_NEW_DESCRIPTION_PATTERN) if description =~ CATALOG_ITEM_OLD_DESCRIPTION_PATTERN
    description
  end

end