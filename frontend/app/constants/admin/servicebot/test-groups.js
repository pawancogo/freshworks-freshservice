const SELECT_CHANNELS_OPTIONS = (intl, appName) => {
	return [
		{
			name: 'yes',
			title: intl.t(`fs.servicebot.controlled_rollout.user_channel_config.create_${appName}_channel_title`),
			desc: intl.t('fs.servicebot.controlled_rollout.user_channel_config.create_channel_desc'),
			showTag: true,
			tagType: 'success',
			tagName: intl.t('fs.common.recommended'),
			showYieldComponent: true,
			checked: false
		},
		{
			name: 'no',
			title: intl.t('fs.servicebot.controlled_rollout.user_channel_config.do_it_later_title'),
			desc: intl.t('fs.servicebot.controlled_rollout.user_channel_config.do_it_later_desc'),
			checked: false
		}
	]
}
const baseKey = 'fs.servicebot.controlled_rollout.user_channel_config';
const MODAL_CONFIG = {
	/** 
	 * This constant is used to set the translation keys for the modal
	 * When the user dropdown and channel fields are both present
	 * This is used in the controlled rollout modal
	**/
	USERS_AND_CHANNELS: {
		modalTitle: `${baseKey}.modal_title`,
		submitButtonText: `${baseKey}.launch_now`,
		successMsg: `${baseKey}.config_success_msg`
	},
	/**
	 * When the user dropdown is present and the channel field is not
	 * This is used in the controlled rollout modal
	 */
	ONLY_USERS: {
		modalTitle: `${baseKey}.user_edit_title`,
		submitButtonText: 'fs.common.update',
		successMsg: `${baseKey}.users_success_msg`
	},
	/**
	 * When the channel field is present and the user dropdown is not
	 * This is used in the controlled rollout modal
	 */
	ONLY_CHANNELS: {
		modalTitle: 'fs.servicebot.controlled_rollout.channel.create_channel',
		submitButtonText: 'fs.common.create',
		successMsg: `${baseKey}.channel_success_msg`
	}
}

export { SELECT_CHANNELS_OPTIONS, MODAL_CONFIG  }
