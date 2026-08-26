module.exports = {
	reporters: ['html', 'json'],
	parallel: true,
	excludes: [
		'*/mirage/**/*',
		'freshservice/components/app-components/search-textbox/**',
		'freshservice/components/app-layout/app-container/**',
		'freshservice/components/app-layout/app-footer/**',
		'freshservice/components/app-layout/app-header/**',
		'freshservice/components/app-layout/app-navigation/**',
		'**/*.stories.js'
	]
}
