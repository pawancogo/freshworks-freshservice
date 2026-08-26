/*

// We have excluded this file in production build. Need to revisite this codebase

import Component from '@ember/component';
import {inject as service} from '@ember/service';
import {get} from '@ember/object';
import {reads} from "@ember/object/computed";
import injectScript from 'ember-inject-script';
import appConfigs from 'freshservice/constants/app-config';

export default Component.extend({
  tagName: "footer",
  classNames: "app-footer",
	currentUser: service(),
	currentAccount: service(),
  init() {
    this._super(...arguments);
    let presence = get(this, 'currentUser.contact.email');
    let fwConfig = {
      "queryString": `&widgetType=popup&screenshot=no&helpdesk_ticket[requester]=${presence}`,
      "widgetType": "popup",
      "buttonText": "Support",
      "buttonColor": "white",
      "buttonBg": "#006063",
      "backgroundImage": "",
      "alignment": "4",
      "offset": "-500px",
      "formHeight": "550px",
      "url": appConfigs["supportUrl"]
    };
    injectScript("https://assets.freshservice.com/widget/freshwidget.js").then(() => {
			// (Admin->Support Channel->Feedback widget) 'admin/widget_config/index' sets the current account url as the widget-iframe src
			// instead of AppConfig['support_url']
			if(window.widget_config) {
				fwConfig["url"] = document.getElementById('#freshwidget-frame').getAttribute('src');
				fwConfig["queryString"] = "";
			}
      //window.FreshWidget.init(fwConfig);
    });
  },
  communityURL: appConfigs["supportUrl"] + "/support/discussions",
  privacyURL: appConfigs["privacyUrl"],
  websiteURL: appConfigs["websiteUrl"],
  newTicketURL: appConfigs["supportUrl"] + "/support/tickets/new",
  showFooter: reads("currentAccount.showFooter") // show company name in the footer ?
});
*/
