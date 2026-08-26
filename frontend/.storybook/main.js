// eslint-disable-next-line no-undef
module.exports = {
	// configure where to  look for stories
	stories: [
		'../app/components/**/*.mdx',
		'../app/components/**/*.stories.js',
		'../app/services/**/*.mdx',
		'../app/helpers/**/*.mdx',
		'../app/utils/**/*.mdx',
	],

	// addons used
	addons: [
		{
			name: '@storybook/addon-essentials',
			options: {
				backgrounds: false, // disable the backgrounds addon
			},
		},
		'@storybook/addon-a11y',
	],

	// From where to serve storybook
	staticDirs: ['../dist-story'],

	framework: '@storybook/ember',

	core: {
		disableTelemetry: true, // Disables telemetry
	},

	// Add required assets to the head
	previewHead: (head) => {
		return `${head}
      <meta name="freshservice/config/environment" content="%7B%22rootURL%22%3A%22%2Fa%2F%22%2C%22APP%22%3A%7B%22rootElement%22%3A%22%23root%22%2C%22LOG_ACTIVE_GENERATION%22%3Afalse%2C%22LOG_VIEW_LOOKUPS%22%3Afalse%2C%22autoboot%22%3Afalse%2C%22renderInEmber%22%3Atrue%2C%22name%22%3A%22freshservice%22%2C%22version%22%3A%220.0.1%2B29c84e92%22%7D%7D" />
      <link rel="stylesheet" href="/a/assets/freshservice-test.css" />
      <link rel="stylesheet" href="/a/assets/freshservice.css" />
      <link rel="stylesheet" href="/a/assets/fs-modules-test.css" />
      <script>
        // Global Support variable for Storybook
        window.Support = {
          email: () => "support@freshworks.com"
        };
      </script>`;
	}
};
