const TICKET_ARCHIVE_AFTER_OPTIONS = (intl) => {
	return [
		{
			'id': '6',
			'label': intl.t('fs.module_admin.data_archival.ticket_archival_options.six_months')
		},
		{
			'id': '12',
			'label': intl.t('fs.module_admin.data_archival.ticket_archival_options.one_year')
		},
		{
			'id': '18',
			'label': intl.t('fs.module_admin.data_archival.ticket_archival_options.one_and_half_year')
		},
		{
			'id': '24',
			'label': intl.t('fs.module_admin.data_archival.ticket_archival_options.two_years')
		},
		{
			'id': '36',
			'label': intl.t('fs.module_admin.data_archival.ticket_archival_options.three_years')
		}
	]
}

const DEFAULT_TICKET_ARCHIVE_OPTION = 12 // 1 Year

const ARCHIVAL_URL = "archival_config";

export {
    TICKET_ARCHIVE_AFTER_OPTIONS,
    DEFAULT_TICKET_ARCHIVE_OPTION,
    ARCHIVAL_URL
}
