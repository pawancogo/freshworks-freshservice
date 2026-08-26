import Service, { inject as service } from '@ember/service';
import injectScript from 'ember-inject-script';

export default class FreshsurveyService extends Service {
  @service currentUser;
  @service currentAccount;

  show() {
    if (!this.currentUser.showNPSSurvey) {
      return;
    }
    injectScript("https://cdn.surveyserv.com/widget.min.js").then(() => {
      let surveyPopupEl = document.getElementById('web_based_survey_popup')
      if (surveyPopupEl) {
        surveyPopupEl.parentElement.removeChild(surveyPopupEl);
      }
      const userData = this.currentUser;
      const currentAccount = this.currentAccount;
      window.SurveyWidget.init({
        type: "default",
        delay: 2,
        include_unsubscribe: true,
        survey_id: userData.freshSurveyId,
        survey_collector_id: userData.freshSurveyCollectorId,
        contact: {
            first_name: userData.userFirstname,
            last_name: userData.userLastname,
            work_email: userData.userEmail,
            user_created_date : new Date(userData.userCreatedAt).toISOString(),
            product: "Freshservice",
            account_identifier: userData.userId.toString(),
            prod_acc_id: currentAccount.productName + " - " + currentAccount.id,
            plan: currentAccount.subscription.subscription_plan.toLowerCase(),
            account_status: currentAccount.subscription.state,
            user_id: userData.userId.toString(),
            role: userData.userRoles.join(", ")
            }
        });
    });
  }
}
