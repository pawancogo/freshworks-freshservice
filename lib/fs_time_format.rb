module FsTimeFormat

  TIME_FORMATS = { default: '12h', military: '24h' }.freeze
  FORMAT_MAPPINGS = { timepicker: { '24h' => 'G:i', '12h' => 'g:ia' },
                      moment: { '24h' => 'H:mm', '12h' => 'h:mma' },
                      datejs: { '24h' => 'H:mm', '12h' => 'h:mm tt' },
                      strftime: { '24h' => '%k:%M', '12h' => '%l:%M%P' },
                      set_midnight: { '24h' => '0:00', '12h' => '12:00am'}
                     }.freeze

  def self.find_time_format
    User.current ? User.current.time_format : (Account.current ? Account.current.time_format : TIME_FORMATS[:default])
  end

  def self.fetch_account_format
    Account.current ? Account.current.time_format : TIME_FORMATS[:default]
  end

  def self.time_format_mappings
    mappings_for_format(find_time_format)
  end

  def self.mappings_for_format(tm_format)
    { fs_time_format: tm_format,
      default: tm_format == TIME_FORMATS[:default],
      moment: FORMAT_MAPPINGS[:moment][tm_format],
      datejs: FORMAT_MAPPINGS[:datejs][tm_format],
      timepicker: FORMAT_MAPPINGS[:timepicker][tm_format],
      strftime: FORMAT_MAPPINGS[:strftime][tm_format],
      set_midnight: FORMAT_MAPPINGS[:set_midnight][tm_format]
    }
  end

end