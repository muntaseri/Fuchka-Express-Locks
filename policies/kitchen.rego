package kitchen

import rego.v1

containers contains container if {
	input.kind == "Pod"
	some container in object.get(object.get(input, "spec", {}), "containers", [])
}

containers contains container if {
	input.kind != "Pod"
	pod_spec := object.get(
		object.get(object.get(input, "spec", {}), "template", {}),
		"spec",
		{},
	)
	some container in object.get(pod_spec, "containers", [])
}

volumes contains volume if {
	input.kind == "Pod"
	some volume in object.get(object.get(input, "spec", {}), "volumes", [])
}

volumes contains volume if {
	input.kind != "Pod"
	pod_spec := object.get(
		object.get(object.get(input, "spec", {}), "template", {}),
		"spec",
		{},
	)
	some volume in object.get(pod_spec, "volumes", [])
}

deny contains msg if {
	some container in containers
	object.get(object.get(container, "securityContext", {}), "privileged", false) == true
	msg := sprintf("container %q must not run privileged", [object.get(container, "name", "unnamed")])
}

deny contains msg if {
	some volume in volumes
	object.get(volume, "hostPath", null) != null
	msg := sprintf("hostPath volume %q is not allowed", [object.get(volume, "name", "unnamed")])
}

deny contains msg if {
	some change in input.resource_changes
	change.type == "aws_security_group"
	after := object.get(change.change, "after", {})
	some ingress in object.get(after, "ingress", [])
	some cidr in object.get(ingress, "cidr_blocks", [])
	cidr == "0.0.0.0/0"
	msg := sprintf("security group %q must not allow ingress from 0.0.0.0/0", [change.address])
}

deny contains msg if {
	some change in input.resource_changes
	change.type == "aws_ebs_volume"
	after := object.get(change.change, "after", {})
	object.get(after, "encrypted", false) != true
	msg := sprintf("EBS volume %q must be encrypted", [change.address])
}
