import ApplicationSerializer from 'freshservice/serializers/application';
import { inject as service } from '@ember/service';

export default class MSPLocationSerializer extends ApplicationSerializer {
  @service currentAccount;

  normalize(modelClass, locationHash, prop) {
    let { state, country, city, zipcode, line1: addressline } = locationHash.address || {};
    locationHash.state = state;
    locationHash.city = city;
    locationHash.country = country;
    locationHash.zipcode = zipcode;
    locationHash.addressline = addressline;
    locationHash.contactName = locationHash.contact_name;
    return super.normalize(modelClass, locationHash, prop);
  }

  serialize(snapshot) {
    let json = super.serialize(snapshot);

    let addressFields = {};
    for(const key in json) {
      if (key === 'state' || key === 'zipcode' || key === 'country' || key === 'city') {
        addressFields[key] = json[key];
        delete json[key];
      } else if (key === 'addressline') {
        addressFields.line1 = json[key];
        delete json[key];
      }
      else if (key === 'address' && typeof json[key] === 'string') {
        addressFields.line1 = json[key];
        delete json[key];
      }
    }

    if (Object.keys(addressFields).length) {
      json.address = addressFields;
    }

    if (snapshot.adapterOptions?.clientId) {
      json.workspace_id = snapshot.adapterOptions.clientId;
    }
    return json;
  }
}

