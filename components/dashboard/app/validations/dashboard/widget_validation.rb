# frozen_string_literal: true

module Dashboard
  class WidgetValidation < ApiValidation
    include Dashboard::Constants

    attr_accessor :id, :type, :name, :module_type, :config_data, :x, :y, :height, :width, :active
    attr_accessor :filter_id, :sub_filter_id, :threshold_min, :group, :category, :color, :threshold_alert, :sub_module_type, :options

    validates_presence_of :type, :name, :x, :y, :height, :width, :config_data, on: :create
    validates_presence_of :type, :name, :x, :y, :height, :width, :config_data, unless: -> { id }
    validates :id, custom_numericality: { only_integer: true, greater_than: 0 }
    validates :module_type, data_type: { rules: Integer }
    validates_presence_of :module_type, if: -> { id } # update
    # while creating agent_availability widget the module_type is not sent in current front end code
    validates_presence_of :module_type, if: -> { !id and !type.eql?(WIDGET_MODULE_TOKEN_BY_NAME['agent_availability']) } # create
    validates :name, data_type: { rules: String }
    validates :x, data_type: { rules: Integer }
    validates :y, data_type: { rules: Integer }
    validates :height, data_type: { rules: Integer }
    validates :width, data_type: { rules: Integer }
    validates :config_data, data_type: { rules: Hash }
    validates :active, data_type: { rules: 'Boolean' }

    validate :validate_height
    validate :validate_width
    validate :validate_module_type

    def widget_name
      # define definition while inheriting in subclass
    end

    def widget_id
      # define definition while inheriting in subclass
    end

    def validate_height
      height_error unless (WIDGET_HEIGHT_MAPPER[widget_id]).eql?(height)
    end

    def validate_width
      width_error unless (WIDGET_WIDTH_MAPPER[widget_id]).eql?(width)
    end

    def validate_module_type
      # define definition while inheriting in subclass
    end

    def module_error
      @errors.add(:module_type, I18n.t('validation.dashboard.widget.module_error', widget_name: widget_name))
    end

    def height_error
      @errors.add(:height, I18n.t('validation.dashboard.widget.height_error', widget_name: widget_name))
    end

    def width_error
      @errors.add(:width, I18n.t('validation.dashboard.widget.width_error', widget_name: widget_name))
    end
  end
end
