# Kitchen rules written as code - starter policy set for Mission 2.
#
# Validate configuration with:
#   conftest test --policy policies <path>
#
# These rules intentionally start small; add one rule per incident/lesson.
package kitchen

# Rule: no security group may be open to the whole internet (0.0.0.0/0).
deny[msg] {
  input.resource_type == "aws_security_group"
  input.values.ingress[0].cidr_blocks[0] == "0.0.0.0/0"
  msg := "Security group must not be open to 0.0.0.0/0"
}

# Rule: containers must declare a non-root user.
deny[msg] {
  input.user == ""
  msg := "Container must declare a non-root USER"
}
