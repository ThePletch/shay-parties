locals {
  log_retention_in_days                 = 30
  application_log_group_name            = "${var.name}-logs"
  image_transform_lambda_log_group_name = "/aws/lambda/${var.name}-image-transform"
}

data "aws_cloudwatch_log_groups" "application" {
  log_group_name_prefix = local.application_log_group_name
}

data "aws_cloudwatch_log_groups" "image_transform_lambda" {
  count = var.create_image_transform_lambda ? 1 : 0

  log_group_name_prefix = local.image_transform_lambda_log_group_name
}

resource "aws_cloudwatch_log_group" "application" {
  name              = local.application_log_group_name
  retention_in_days = local.log_retention_in_days
}

resource "aws_cloudwatch_log_group" "image_transform_lambda" {
  count = var.create_image_transform_lambda ? 1 : 0

  name              = local.image_transform_lambda_log_group_name
  retention_in_days = local.log_retention_in_days
}

import {
  for_each = contains(data.aws_cloudwatch_log_groups.application.log_group_names, local.application_log_group_name) ? toset([local.application_log_group_name]) : toset([])

  to = aws_cloudwatch_log_group.application
  id = each.value
}

import {
  for_each = var.create_image_transform_lambda && contains(data.aws_cloudwatch_log_groups.image_transform_lambda[0].log_group_names, local.image_transform_lambda_log_group_name) ? toset([local.image_transform_lambda_log_group_name]) : toset([])

  to = aws_cloudwatch_log_group.image_transform_lambda[0]
  id = each.value
}
