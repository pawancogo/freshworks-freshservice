import Service from '@ember/service';

export default class DevopsService extends Service {
    allApps;
    selectedApp;

    set devopsApps(allApps) {
        //setting the apps with configs from marketplace
        this.allApps = allApps;
    }

    get devopsApps() {
        //retriving the apps with configs to redirect when the apps are already installed
        return this.allApps;
    }

    set selectedDevopsApp(selectedApp) {
        //setting the selectedApp(eg. Azure, github) when connections/recipes list page loaded
        this.selectedApp = selectedApp;
    }

    get selectedDevopsApp() {
        //retriving the selectedApp which we need prepopulate the app details in credentials
        return this.selectedApp;
    }

}
