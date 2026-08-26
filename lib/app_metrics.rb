module AppMetrics
	MIXPANEL_ID = YAML.load_file(File.join(Rails.root, 'config', 'app_metrics.yml'))["mixpanel"]
  FRESHFONE_METRICS = YAML.load_file(File.join(Rails.root, 'config', 'app_metrics.yml'))["kissmetrics"]["freshfone"][Rails.env]
end
