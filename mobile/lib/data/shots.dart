// The guided photo list. The backend has the same list (backend/src/rules/shots.js): change both together.
class Shot {
  const Shot(this.id, this.section, this.title, this.guide, {this.video = false});

  final bool video; // a short clip instead of a photo
  final String id;
  final String section;
  final String title;
  final String guide;
}

const int kMaxPhotos = 30;

const List<Shot> kShots = [
  Shot('front', 'Outside', 'Front of the car', 'Stand about 3 metres in front. Keep the whole front in the frame: bonnet, bumper and both headlights.'),
  Shot('rear', 'Outside', 'Back of the car', 'Stand about 3 metres behind. Keep the boot, bumper and both tail lights in the frame.'),
  Shot('left', 'Outside', 'Left side', 'Stand 3 metres away, level with the middle of the car. Show the whole left side from bumper to bumper.'),
  Shot('right', 'Outside', 'Right side', 'Stand 3 metres away, level with the middle of the car. Show the whole right side from bumper to bumper.'),
  Shot('engine', 'Engine', 'Engine bay', 'Open the bonnet fully and shoot from above so the whole engine area is visible. Use daylight and avoid flash glare.'),
  Shot('engine_oil', 'Engine', 'Oil cap and dipstick', 'Close-up of the oil filler cap (look at the underside for sludge) or of the dipstick with the oil on it.'),
  Shot('tyre_fl', 'Tyres', 'Front left tyre', 'Crouch and fill the frame with the tread and the side of the tyre.'),
  Shot('tyre_fr', 'Tyres', 'Front right tyre', 'Crouch and fill the frame with the tread and the side of the tyre.'),
  Shot('tyre_rl', 'Tyres', 'Rear left tyre', 'Crouch and fill the frame with the tread and the side of the tyre.'),
  Shot('tyre_rr', 'Tyres', 'Rear right tyre', 'Crouch and fill the frame with the tread and the side of the tyre.'),
  Shot('interior', 'Inside', 'Front seats', 'Open a front door and show both front seats: the covers, cushions and any tears or stains.'),
  Shot('steering', 'Inside', 'Steering wheel', 'Sit in or lean into the driver seat and show the whole steering wheel: the grip, centre cover and buttons.'),
  Shot('rear_seats', 'Inside', 'Rear seats', 'Open a rear door and show the whole rear seat and the floor carpet.'),
  Shot('dashboard', 'Inside', 'Dashboard with ignition on', 'Switch the ignition on (the engine can stay off). Show the whole dashboard with the warning lights visible.'),
  Shot('odometer', 'Inside', 'Odometer', 'Close-up of the odometer. The numbers must be sharp and easy to read.'),
  Shot('boot', 'Boot and underneath', 'Boot', 'Open the boot and show the floor, the spare wheel area and the edges for rust or water marks.'),
  Shot('underbody', 'Boot and underneath', 'Under the front of the car', 'Crouch and photograph under the front bumper and engine area. Look for wet patches, rust and damage.'),
  Shot('video_walkaround', 'Short videos', 'Walk-around video', 'Walk slowly around the whole car in 20 to 30 seconds. Keep the car in the frame and hold the phone steady.', video: true),
  Shot('video_coldstart', 'Short videos', 'Cold start video', 'Film with the bonnet open: start the engine when it is cold. Show the engine and, if you can, the exhaust at the back.', video: true),
  Shot('video_dashboard', 'Short videos', 'Dashboard video', 'Switch the ignition on and film the whole dashboard and the odometer for about 10 seconds.', video: true),
  Shot('plate', 'Boot and underneath', 'Chassis number plate (optional)', 'Close-up of the metal chassis or engine number plate. Do not photograph any papers.'),
];
