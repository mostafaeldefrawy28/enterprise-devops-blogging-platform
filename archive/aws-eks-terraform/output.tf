output "cluster_id" {
  value = aws_eks_cluster.mostafa_mansor_eldefrawy.id
}

output "node_group_id" {
  value = aws_eks_node_group.mostafa_mansor_eldefrawy.id
}

output "vpc_id" {
  value = aws_vpc.mostafa_mansor_eldefrawy_vpc.id
}

output "subnet_ids" {
  value = aws_subnet.mostafa_mansor_eldefrawy_subnet[*].id
}
