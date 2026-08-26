import Model, { attr } from '@ember-data/model';
import { collectionAction } from 'ember-api-actions';

export default class PortalVersion extends Model {
  @attr('number') portal_id;
  @attr('date') updated_at;
  @attr('string') description;
  @attr('string') title;
  @attr content;
  @attr published_by;
  @attr modifiedPages;
  @attr portal;
  @attr('boolean') draft;
  @attr('boolean', {defaultValue: false}) hasError;
  @attr('boolean') supportV1;
  @attr('boolean') tryPortalDesignerErm;
  @attr('boolean') mspEnabled;
  get publishAllowed(){
    return this.draft && !this.supportV1childPortalTryItOUt;
  }
  get supportV1childPortalTryItOUt(){
    return this.supportV1 && this.tryItOut && !this.mainPortal
  }
  
  get supportV1mspEnabled(){
    return this.supportV1 && this.mspEnabled;
  }
  get tryItOut(){
    return this.portal.try_it_out;
  }

  get tryPortalDesignerErm(){
    return this.tryPortalDesignerErm;
  }

  get mainPortal(){
    return this.portal.main_portal;
  }
  get portalUrl(){
    return this.portal.host;
  }
  get portalName(){
    return this.portal.name;
  }
  get previewUrl(){
    return `https://${this.portalUrl}/support/preview`;
  }

  get header() {
    return this.content.template.header;
  }

  get portalHome(){
    return this.content.pages.portal_home;
  }

  get footer(){
    return this.content.template.footer;
  }

  get preferences(){
    return this.content.template.preferences;
  }
	
  get translations(){
    return this.content.translations;
  }

  // POST /api/_/portal-versions/publish
  publish = collectionAction({
    path: 'publish',
    type: 'post',
    urlType: 'findRecord'
  });

  // POST /api/_/portal-versions/draft
  postDraft = collectionAction({
    path: 'draft',
    type: 'post',
    urlType: 'findRecord'
  });

  // POST /api/_/portal-versions/preview
  preview = collectionAction({
    path: 'preview',
    type: 'put',
    urlType: 'findRecord'
  });

  // PUT /api/_/portal-versions/reset
  reset = collectionAction({
    path: 'reset',
    type: 'put',
    urlType: 'findRecord'
  });
}
