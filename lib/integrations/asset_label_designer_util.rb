class Integrations::AssetLabelDesignerUtil

	include Integrations::IntegrationErrors

	PIXEL_PER_INCH = 96

	ASSET_LABEL_DIMENSIONS_LIMIT = {
		:label => {
			:min_width => 0,
			:max_width => 9,
			:min_height => 0,
			:max_height => 6
		},
		:labels_per_row => {
			:min_value => 0,
			:max_value => 25
		},
		:space_between_labels => {
			:min_value => 0,
			:max_value => 100
		}
	}.deep_freeze

	def validate_dimensions(installed_app)
		inputs = installed_app.configs[:inputs]
		label_width = inputs["label_width"].to_f 
		label_height = inputs["label_height"].to_f
		raise_exception unless number_within?(label_width, ASSET_LABEL_DIMENSIONS_LIMIT[:label][:min_width], ASSET_LABEL_DIMENSIONS_LIMIT[:label][:max_width])
		raise_exception unless number_within?(label_height, ASSET_LABEL_DIMENSIONS_LIMIT[:label][:min_height], ASSET_LABEL_DIMENSIONS_LIMIT[:label][:max_height])
		raise_exception if inputs["labels_per_row"].present? && !integer_within?(inputs["labels_per_row"], ASSET_LABEL_DIMENSIONS_LIMIT[:labels_per_row][:min_value], ASSET_LABEL_DIMENSIONS_LIMIT[:labels_per_row][:max_value])
		raise_exception if inputs["space_between_labels"].present? && !integer_within?(inputs["space_between_labels"], ASSET_LABEL_DIMENSIONS_LIMIT[:space_between_labels][:min_value], ASSET_LABEL_DIMENSIONS_LIMIT[:space_between_labels][:max_value])
  raise_exception if inputs['ald_barcode_values'].present? == inputs['ald_qrcode_values'].present?
  %w('ald_barcode_values', 'ald_qrcode_values', 'ald_text_values', 'ald_image_values').each do |element|
			if inputs[element].present?
				element_dimensions = JSON.parse(inputs[element])
				raise_exception unless number_within?(element_dimensions["x"].to_f, ASSET_LABEL_DIMENSIONS_LIMIT[:label][:min_width], (label_width*PIXEL_PER_INCH))
				raise_exception unless number_within?((element_dimensions["x"].to_f + element_dimensions["W"]), ASSET_LABEL_DIMENSIONS_LIMIT[:label][:min_width], (label_width * PIXEL_PER_INCH))
				raise_exception unless number_within?(element_dimensions["y"].to_f, ASSET_LABEL_DIMENSIONS_LIMIT[:label][:min_height], (label_height*PIXEL_PER_INCH))
				raise_exception unless number_within?((element_dimensions["y"].to_f + element_dimensions["H"]), ASSET_LABEL_DIMENSIONS_LIMIT[:label][:min_height], (label_height * PIXEL_PER_INCH))
			end
		end
	end

	private

		def integer_within?(value, min, max)
			 value.to_s.integer? && number_within?(value.to_i, min, max)
		end

		def number_within?(value, min, max)
			value > min && value <= max  # between?() is not usefull here.  Since value must be grater than min, this opetion is not there in between?()
		end

		def raise_exception
			raise AssetLabelDesignerError.new(I18n.t('integrations.asset_label_designer.error'))
		end

end