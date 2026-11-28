import 'package:flutter/material.dart';

enum RoomPreference { single, double, family }

class RoomType {
  RoomType({
    required this.preference,
    required this.name,
    required this.icon,
    required this.description,
    required this.pricePerNight,
    this.isExpanded = false,
  });

  final RoomPreference preference;
  final String name;
  final IconData icon;
  final String description;
  final int pricePerNight;
  bool isExpanded;
}

List<RoomType> buildRooms(RoomPreference preferred) {
  return [
    RoomType(
      preference: RoomPreference.single,
      name: 'Single Room',
      icon: Icons.single_bed,
      description: 'One guest, one single bed, garden view. RM 140 per night.',
      pricePerNight: 140,
      isExpanded: preferred == RoomPreference.single,
    ),
    RoomType(
      preference: RoomPreference.double,
      name: 'Double Room',
      icon: Icons.bed,
      description: 'Two guests, one double bed, city view. RM 180 per night.',
      pricePerNight: 180,
      isExpanded: preferred == RoomPreference.double,
    ),
    RoomType(
      preference: RoomPreference.family,
      name: 'Family Room',
      icon: Icons.family_restroom,
      description: 'Four guests, two beds, living area. RM 260 per night.',
      pricePerNight: 260,
      isExpanded: preferred == RoomPreference.family,
    ),
  ];
}
