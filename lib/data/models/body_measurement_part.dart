import 'package:flutter/material.dart';

enum BodyPartGroup {
  upperBody('Upper Body'),
  leftArm('Left Arm'),
  rightArm('Right Arm'),
  coreTorso('Core & Torso'),
  leftLeg('Left Leg'),
  rightLeg('Right Leg'),
  composition('Body Composition');

  const BodyPartGroup(this.label);
  final String label;
}

class BodyPartDefinition {
  const BodyPartDefinition({
    required this.key,
    required this.shortLabel,
    required this.fullName,
    required this.group,
    required this.side,
    required this.tapeGuide,
    this.pairedKey,
    this.supportsCondition = false,
    this.isPercentage = false,
    this.frontSpot,
    this.backSpot,
    this.frontCalloutLeft = false,
    this.backCalloutLeft = false,
  });

  final String key;
  final String shortLabel;
  final String fullName;
  final BodyPartGroup group;
  final String side; // 'left' | 'right' | 'none'
  final String tapeGuide;
  final String? pairedKey;
  final bool supportsCondition;
  final bool isPercentage;

  /// Normalized (0..1, 0..1) coordinates on front/back body canvas.
  final Offset? frontSpot;
  final Offset? backSpot;
  final bool frontCalloutLeft;
  final bool backCalloutLeft;
}

class BodyPartsCatalog {
  BodyPartsCatalog._();

  static const List<BodyPartDefinition> all = [
    // Upper Body
    BodyPartDefinition(
      key: 'neck',
      shortLabel: 'Neck',
      fullName: 'Neck Circumference',
      group: BodyPartGroup.upperBody,
      side: 'none',
      tapeGuide:
          'Measure just below the larynx (Adam\'s apple) with shoulders relaxed and head looking straight ahead.',
      frontSpot: Offset(0.50, 0.160),
      backSpot: Offset(0.50, 0.165),
      frontCalloutLeft: true,
      backCalloutLeft: true,
    ),
    BodyPartDefinition(
      key: 'shoulders',
      shortLabel: 'Shoulders',
      fullName: 'Shoulder Circumference',
      group: BodyPartGroup.upperBody,
      side: 'none',
      tapeGuide:
          'Wrap the tape horizontally around the widest part of the deltoids with arms relaxed at your sides.',
      frontSpot: Offset(0.68, 0.220),
      backSpot: Offset(0.65, 0.225),
      frontCalloutLeft: false,
      backCalloutLeft: false,
    ),
    BodyPartDefinition(
      key: 'chest',
      shortLabel: 'Chest',
      fullName: 'Chest Circumference',
      group: BodyPartGroup.upperBody,
      side: 'none',
      tapeGuide:
          'Measure horizontally across the fullest part of the chest/pectorals at the end of a normal exhale.',
      frontSpot: Offset(0.56, 0.265),
      backSpot: Offset(0.55, 0.285),
      frontCalloutLeft: false,
      backCalloutLeft: false,
    ),

    // Right Arm (viewer's LEFT in front view, viewer's RIGHT in back view)
    BodyPartDefinition(
      key: 'right_biceps',
      shortLabel: 'R. Biceps',
      fullName: 'Right Upper Arm / Biceps',
      group: BodyPartGroup.rightArm,
      side: 'right',
      pairedKey: 'left_biceps',
      supportsCondition: true,
      tapeGuide:
          'Measure around the peak of the right upper arm midway between shoulder and elbow. Keep relaxed vs flexed consistent.',
      frontSpot: Offset(0.26, 0.305),
      backSpot: Offset(0.72, 0.305),
      frontCalloutLeft: true,
      backCalloutLeft: false,
    ),
    BodyPartDefinition(
      key: 'right_forearm',
      shortLabel: 'R. Forearm',
      fullName: 'Right Forearm Circumference',
      group: BodyPartGroup.rightArm,
      side: 'right',
      pairedKey: 'left_forearm',
      tapeGuide:
          'Measure around the thickest part of the right forearm just below the elbow with the arm extended.',
      frontSpot: Offset(0.20, 0.405),
      backSpot: Offset(0.76, 0.40),
      frontCalloutLeft: true,
      backCalloutLeft: false,
    ),
    BodyPartDefinition(
      key: 'right_wrist',
      shortLabel: 'R. Wrist',
      fullName: 'Right Wrist Circumference',
      group: BodyPartGroup.rightArm,
      side: 'right',
      pairedKey: 'left_wrist',
      tapeGuide:
          'Measure snugly around the narrowest part of the right wrist just above the wrist bone.',
      frontSpot: Offset(0.21, 0.475),
      backSpot: Offset(0.79, 0.475),
      frontCalloutLeft: true,
      backCalloutLeft: false,
    ),

    // Left Arm (viewer's RIGHT in front view, viewer's LEFT in back view)
    BodyPartDefinition(
      key: 'left_biceps',
      shortLabel: 'L. Biceps',
      fullName: 'Left Upper Arm / Biceps',
      group: BodyPartGroup.leftArm,
      side: 'left',
      pairedKey: 'right_biceps',
      supportsCondition: true,
      tapeGuide:
          'Measure around the peak of the left upper arm midway between shoulder and elbow. Keep relaxed vs flexed consistent.',
      frontSpot: Offset(0.74, 0.305),
      backSpot: Offset(0.28, 0.305),
      frontCalloutLeft: false,
      backCalloutLeft: true,
    ),
    BodyPartDefinition(
      key: 'left_forearm',
      shortLabel: 'L. Forearm',
      fullName: 'Left Forearm Circumference',
      group: BodyPartGroup.leftArm,
      side: 'left',
      pairedKey: 'right_forearm',
      tapeGuide:
          'Measure around the thickest part of the left forearm just below the elbow with the arm extended.',
      frontSpot: Offset(0.80, 0.405),
      backSpot: Offset(0.24, 0.40),
      frontCalloutLeft: false,
      backCalloutLeft: true,
    ),
    BodyPartDefinition(
      key: 'left_wrist',
      shortLabel: 'L. Wrist',
      fullName: 'Left Wrist Circumference',
      group: BodyPartGroup.leftArm,
      side: 'left',
      pairedKey: 'right_wrist',
      tapeGuide:
          'Measure snugly around the narrowest part of the left wrist just above the wrist bone.',
      frontSpot: Offset(0.79, 0.475),
      backSpot: Offset(0.21, 0.475),
      frontCalloutLeft: false,
      backCalloutLeft: true,
    ),

    // Core & Torso
    BodyPartDefinition(
      key: 'upper_waist',
      shortLabel: 'Upper Waist',
      fullName: 'Upper Waist Circumference',
      group: BodyPartGroup.coreTorso,
      side: 'none',
      tapeGuide:
          'Measure horizontally around the narrowest part of the upper torso above the navel.',
      frontSpot: Offset(0.45, 0.375),
      backSpot: Offset(0.45, 0.375),
      frontCalloutLeft: true,
      backCalloutLeft: true,
    ),
    BodyPartDefinition(
      key: 'waist',
      shortLabel: 'Waist',
      fullName: 'Waist Circumference (Navel)',
      group: BodyPartGroup.coreTorso,
      side: 'none',
      tapeGuide:
          'Measure horizontally at the level of your belly button without pulling the tape tight or sucking in.',
      frontSpot: Offset(0.50, 0.395),
      backSpot: Offset(0.50, 0.425),
      frontCalloutLeft: true,
      backCalloutLeft: true,
    ),
    BodyPartDefinition(
      key: 'lower_abdomen',
      shortLabel: 'Lower Abs',
      fullName: 'Lower Abdomen Circumference',
      group: BodyPartGroup.coreTorso,
      side: 'none',
      tapeGuide:
          'Measure horizontally about 5 cm (2 inches) below the navel across the lower abdomen.',
      frontSpot: Offset(0.50, 0.465),
      backSpot: Offset(0.50, 0.465),
      frontCalloutLeft: false,
      backCalloutLeft: false,
    ),
    BodyPartDefinition(
      key: 'hips',
      shortLabel: 'Hips',
      fullName: 'Hip / Glutes Circumference',
      group: BodyPartGroup.coreTorso,
      side: 'none',
      tapeGuide:
          'Measure horizontally around the widest part of the hips and glutes with feet together.',
      frontSpot: Offset(0.63, 0.475),
      backSpot: Offset(0.56, 0.515),
      frontCalloutLeft: false,
      backCalloutLeft: false,
    ),

    // Right Leg (viewer's LEFT in front view, viewer's RIGHT in back view)
    BodyPartDefinition(
      key: 'right_thigh',
      shortLabel: 'R. Quad',
      fullName: 'Right Upper Thigh / Quadriceps',
      group: BodyPartGroup.rightLeg,
      side: 'right',
      pairedKey: 'left_thigh',
      tapeGuide:
          'Measure horizontally around the thickest part of the right upper thigh just below the gluteal fold.',
      frontSpot: Offset(0.37, 0.605),
      backSpot: Offset(0.59, 0.60),
      frontCalloutLeft: true,
      backCalloutLeft: false,
    ),
    BodyPartDefinition(
      key: 'right_mid_thigh',
      shortLabel: 'R. Mid-Thigh',
      fullName: 'Right Mid-Thigh Circumference',
      group: BodyPartGroup.rightLeg,
      side: 'right',
      pairedKey: 'left_mid_thigh',
      tapeGuide:
          'Measure midway between the hip crease and the top of the right kneecap.',
      frontSpot: Offset(0.41, 0.665),
      backSpot: Offset(0.59, 0.665),
      frontCalloutLeft: true,
      backCalloutLeft: false,
    ),
    BodyPartDefinition(
      key: 'right_calf',
      shortLabel: 'R. Calf',
      fullName: 'Right Calf Circumference',
      group: BodyPartGroup.rightLeg,
      side: 'right',
      pairedKey: 'left_calf',
      tapeGuide:
          'Measure horizontally around the fullest part of the right calf while standing with weight even.',
      frontSpot: Offset(0.35, 0.775),
      backSpot: Offset(0.59, 0.795),
      frontCalloutLeft: true,
      backCalloutLeft: false,
    ),
    BodyPartDefinition(
      key: 'right_ankle',
      shortLabel: 'R. Ankle',
      fullName: 'Right Ankle Circumference',
      group: BodyPartGroup.rightLeg,
      side: 'right',
      pairedKey: 'left_ankle',
      tapeGuide:
          'Measure around the narrowest point of the right ankle just above the ankle bones.',
      frontSpot: Offset(0.41, 0.895),
      backSpot: Offset(0.59, 0.895),
      frontCalloutLeft: true,
      backCalloutLeft: false,
    ),

    // Left Leg (viewer's RIGHT in front view, viewer's LEFT in back view)
    BodyPartDefinition(
      key: 'left_thigh',
      shortLabel: 'L. Quad',
      fullName: 'Left Upper Thigh / Quadriceps',
      group: BodyPartGroup.leftLeg,
      side: 'left',
      pairedKey: 'right_thigh',
      tapeGuide:
          'Measure horizontally around the thickest part of the left upper thigh just below the gluteal fold.',
      frontSpot: Offset(0.63, 0.605),
      backSpot: Offset(0.41, 0.60),
      frontCalloutLeft: false,
      backCalloutLeft: true,
    ),
    BodyPartDefinition(
      key: 'left_mid_thigh',
      shortLabel: 'L. Mid-Thigh',
      fullName: 'Left Mid-Thigh Circumference',
      group: BodyPartGroup.leftLeg,
      side: 'left',
      pairedKey: 'right_mid_thigh',
      tapeGuide:
          'Measure midway between the hip crease and the top of the left kneecap.',
      frontSpot: Offset(0.59, 0.665),
      backSpot: Offset(0.41, 0.665),
      frontCalloutLeft: false,
      backCalloutLeft: true,
    ),
    BodyPartDefinition(
      key: 'left_calf',
      shortLabel: 'L. Calf',
      fullName: 'Left Calf Circumference',
      group: BodyPartGroup.leftLeg,
      side: 'left',
      pairedKey: 'right_calf',
      tapeGuide:
          'Measure horizontally around the fullest part of the left calf while standing with weight even.',
      frontSpot: Offset(0.65, 0.775),
      backSpot: Offset(0.41, 0.795),
      frontCalloutLeft: false,
      backCalloutLeft: true,
    ),
    BodyPartDefinition(
      key: 'left_ankle',
      shortLabel: 'L. Ankle',
      fullName: 'Left Ankle Circumference',
      group: BodyPartGroup.leftLeg,
      side: 'left',
      pairedKey: 'right_ankle',
      tapeGuide:
          'Measure around the narrowest point of the left ankle just above the ankle bones.',
      frontSpot: Offset(0.59, 0.895),
      backSpot: Offset(0.41, 0.895),
      frontCalloutLeft: false,
      backCalloutLeft: true,
    ),

    // Body Fat %
    BodyPartDefinition(
      key: 'body_fat_pct',
      shortLabel: 'Body Fat',
      fullName: 'Body Fat Percentage',
      group: BodyPartGroup.composition,
      side: 'none',
      isPercentage: true,
      tapeGuide:
          'Enter a manually measured body fat percentage (e.g. from calipers or DEXA). Never auto-estimated from circumference alone.',
    ),
  ];

  static final Map<String, BodyPartDefinition> byKey = {
    for (final p in all) p.key: p,
  };

  /// Primary callouts shown beside the anatomical model without clutter.
  static const List<String> primaryCalloutKeys = [
    'neck',
    'shoulders',
    'chest',
    'right_biceps',
    'left_biceps',
    'right_forearm',
    'left_forearm',
    'waist',
    'hips',
    'right_thigh',
    'left_thigh',
    'right_calf',
    'left_calf',
  ];

  static const List<(String title, String leftKey, String rightKey)>
  symmetryPairs = [
    ('Biceps', 'left_biceps', 'right_biceps'),
    ('Forearm', 'left_forearm', 'right_forearm'),
    ('Wrist', 'left_wrist', 'right_wrist'),
    ('Quadriceps', 'left_thigh', 'right_thigh'),
    ('Mid-Thigh', 'left_mid_thigh', 'right_mid_thigh'),
    ('Calf', 'left_calf', 'right_calf'),
    ('Ankle', 'left_ankle', 'right_ankle'),
  ];
}
