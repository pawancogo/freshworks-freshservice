const LOCAL_CONFIG = '../config/local';
const DEV_MODES = ['development', 'test', 'story'];

module.exports = {

	getLocalConfig: (buildEnvironment) => {
		const isDevMode = DEV_MODES.includes(buildEnvironment);
		let localEnv = { config: {} };

		if (isDevMode) {
			localEnv = require(LOCAL_CONFIG); // require is safe here, as the file will always be present

			// Cleanup entries with dummy keys
			let attr, key;
			for ([attr, { key }] of Object.entries(localEnv.config)) {
				key === 'dummy' && delete localEnv.config[attr];
			}
		}

		// Skip considering local config for staging & production
		return localEnv.config;
	},

	postChecks: (ENV, buildEnvironment) => {
		/**
		 * NOTE : Check the presence of the Froala key after all the merges, in the given environment (local or stack)
		 * The presence of froala key inside local.js is MANDATORY for the build to pass, except for DEV mode
		 */
		let { key: froalaEditorKey } = ENV['ember-froala-editor'];

		if (!froalaEditorKey) {
			if (buildEnvironment !== 'development') {
				throw new Error(
					[
						`[FROALA-KEY-CHECK] ember-froala-editor add-on is missing its key. Please help find it by :`,
						`>> For Local : Replacing 'dummy' with actual key in 'frontend/config/local.js'`,
						`>> For CI/Stack : Ensuring that the environment variable 'FROALA_EDITOR_KEY' is being passed for the 'ember build' command`
					].join('\n')
				);
			} // else { do nothing } --> froala key check is intentionally excluded for DEV mode
		}
	}
};
