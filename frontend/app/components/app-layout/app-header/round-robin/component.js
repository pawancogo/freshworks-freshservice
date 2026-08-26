
// We have excluded this file in production build. Need to revisite this codebase

import Component from '@ember/component';
import { inject as service } from '@ember/service';
import fetch from 'fetch';
import { get } from '@ember/object';
export default Component.extend({
    isRoundRobinEnabled:true,
    isLoading: false,
    currentUser: service(),
    currentAccount: service(),
    click(){
      this.set('isLoading',true);
      let currentUser = this.get('currentUser');
      fetch(`/api/_/agents/${currentUser.id}/toggle_availability`,
        {method:'PUT',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': get(this, 'currentAccount').getCsrfToken(),
        }
      })
        .then(resp=>resp.json())
        .then(()=>{
          // console.log(resp);
          this.set('isLoading',false);
          this.set('isRoundRobinEnabled',!this.get('isRoundRobinEnabled' ));
        });
    }
});
