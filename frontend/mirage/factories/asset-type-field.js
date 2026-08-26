import { Factory } from "ember-cli-mirage";
import faker from "faker";

const ANCESTRY_TYPES = [
    ["Hardware"], ["Software"], ["Network"], ["Consumable"], ["Document"], ["Hardware", "Computer"], 
    ["Hardware", "Router"], ["Hardware", "Switch"], ["Hardware", "Access Point"], ["Hardware", "Firewall"], 
    ["Services", "IT Service"], ["Services", "Business Service"], ["Hardware", "Printer"], ["Hardware", "Storage", "Disk"], 
    ["Cloud", "AWS", "EC2"], ["Cloud", "AWS", "RDS"], ["Cloud", "AWS", "EBS"], ["Hardware", "Computer", "Server", "VMware Server"]
];

export default Factory.extend({

    id(i) {
        return ++i;
    },

    default() {
        return this.id <= 10;
    },

	ancestry() {
		return this.default ? null : faker.random.arrayElement(ANCESTRY_TYPES);
	},

    name() {
        return this.default ? faker.random.word() : null;
    },

	label() {
		return faker.random.word();
	},

    type_field_id() {
        return this.default ? null : faker.random.number();
    }

});
