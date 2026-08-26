import Transform from '@ember-data/serializer/transform';
import { inject as service } from '@ember/service';
import { pad } from 'freshservice/utils/common';
import TimeUtil from 'freshservice/utils/time-util';

export default class HoursTransform extends Transform {
  @service moment;
  deserialize(serialized) {
    return serialized;
  }

  serialize(deserialized) {
    if(deserialized.length) {
      const isHHMMString = (/(^[0-9]*:([0-5][0-9]{0,1}|[0-9])$)/).test(deserialized);
      let transformedValue;
      if(isHHMMString) {
        transformedValue = deserialized.split(":").map(digit => pad(digit)).join(":");
      } else {
        const timeInSecs = TimeUtil.getSecsFromDecimalTime(deserialized);
        transformedValue = TimeUtil.getTimeStringFromSeconds(timeInSecs);
      }
      return transformedValue;
    }
  }
}
