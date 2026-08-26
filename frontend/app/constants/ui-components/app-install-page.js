const APP_INFO_TABS = (app)=>{
	return [{
		name: 'overview',
		render: true,
		component: app.overview
	},{
		name: 'how_to_install',
		render: true,
		component: app.howToInstall
	}];
}

export { APP_INFO_TABS };
