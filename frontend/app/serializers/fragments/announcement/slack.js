import ApplicationSerializer from '../../application';

export default class slackSerializer extends ApplicationSerializer {
  attrs = {
    publish_type: {
      serialize: false
    }
  }

}
