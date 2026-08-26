import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

const ACTION_TYPES = [
    'logged_user_problem',
    'itil_note_deleted',
    'itil_note_added',
];

const OBJECT_TYPES = ['Itil::Problem']

export default Factory.extend({
	id(i) {
		return ++i;
	},
	object_id(i) {
		return ++i
	},
	object_type() {
		return faker.random.arrayElement(OBJECT_TYPES);
	},
  title() {
    return faker.lorem.sentence(10);
  },
  performer() {
    return {
      'type': 'user',
      'performer_type': {
        'id': 215859,
        'name': 'FSAgent1 Automation',
        'avatar': 'https://swamirailstestaccinfocity12.myfreshworks.dev/api/v2/users/553799280470707641/image?variant=SMALL',
        'is_agent': true,
        'deleted': false,
        'job_title': null,
        'email': 'fs.test12@gmail.com',
        'phone': null,
        'mobile': null
      }
    }
  },
	performed_at() {
		return faker.date.past().toISOString();
	},
	actions() {
		return [
      {
        'type': faker.random.arrayElement(ACTION_TYPES),
        'content': {
          'responder': {
            'id': 222484,
            'data': 'Fs.test14'
          }
        }
      }
    ]
	}
})
