// The guided photo list. The app has the same list (mobile/lib/data/shots.dart): change both together.
const SHOTS = [
  {
    "id": "front",
    "section": "Outside",
    "title": "Front of the car",
    "family": "exterior",
    "guide": "Stand about 3 metres in front. Keep the whole front in the frame: bonnet, bumper and both headlights."
  },
  {
    "id": "rear",
    "section": "Outside",
    "title": "Back of the car",
    "family": "exterior",
    "guide": "Stand about 3 metres behind. Keep the boot, bumper and both tail lights in the frame."
  },
  {
    "id": "left",
    "section": "Outside",
    "title": "Left side",
    "family": "exterior",
    "guide": "Stand 3 metres away, level with the middle of the car. Show the whole left side from bumper to bumper."
  },
  {
    "id": "right",
    "section": "Outside",
    "title": "Right side",
    "family": "exterior",
    "guide": "Stand 3 metres away, level with the middle of the car. Show the whole right side from bumper to bumper."
  },
  {
    "id": "engine",
    "section": "Engine",
    "title": "Engine bay",
    "family": "engine",
    "guide": "Open the bonnet fully and shoot from above so the whole engine area is visible. Use daylight and avoid flash glare."
  },
  {
    "id": "engine_oil",
    "section": "Engine",
    "title": "Oil cap and dipstick",
    "family": "engine",
    "guide": "Close-up of the oil filler cap (look at the underside for sludge) or of the dipstick with the oil on it."
  },
  {
    "id": "tyre_fl",
    "section": "Tyres",
    "title": "Front left tyre",
    "family": "tyre",
    "guide": "Crouch and fill the frame with the tread and the side of the tyre."
  },
  {
    "id": "tyre_fr",
    "section": "Tyres",
    "title": "Front right tyre",
    "family": "tyre",
    "guide": "Crouch and fill the frame with the tread and the side of the tyre."
  },
  {
    "id": "tyre_rl",
    "section": "Tyres",
    "title": "Rear left tyre",
    "family": "tyre",
    "guide": "Crouch and fill the frame with the tread and the side of the tyre."
  },
  {
    "id": "tyre_rr",
    "section": "Tyres",
    "title": "Rear right tyre",
    "family": "tyre",
    "guide": "Crouch and fill the frame with the tread and the side of the tyre."
  },
  {
    "id": "interior",
    "section": "Inside",
    "title": "Front seats",
    "family": "interior",
    "guide": "Open a front door and show both front seats: the covers, cushions and any tears or stains."
  },
  {
    "id": "steering",
    "section": "Inside",
    "title": "Steering wheel",
    "family": "interior",
    "guide": "Sit in or lean into the driver seat and show the whole steering wheel: the grip, centre cover and buttons."
  },
  {
    "id": "rear_seats",
    "section": "Inside",
    "title": "Rear seats",
    "family": "interior",
    "guide": "Open a rear door and show the whole rear seat and the floor carpet."
  },
  {
    "id": "dashboard",
    "section": "Inside",
    "title": "Dashboard with ignition on",
    "family": "dashboard",
    "guide": "Switch the ignition on (the engine can stay off). Show the whole dashboard with the warning lights visible."
  },
  {
    "id": "odometer",
    "section": "Inside",
    "title": "Odometer",
    "family": "dashboard",
    "guide": "Close-up of the odometer. The numbers must be sharp and easy to read."
  },
  {
    "id": "boot",
    "section": "Boot and underneath",
    "title": "Boot",
    "family": "boot",
    "guide": "Open the boot and show the floor, the spare wheel area and the edges for rust or water marks."
  },
  {
    "id": "underbody",
    "section": "Boot and underneath",
    "title": "Under the front of the car",
    "family": "underbody",
    "guide": "Crouch and photograph under the front bumper and engine area. Look for wet patches, rust and damage."
  },
  {
    "id": "video_walkaround",
    "section": "Short videos",
    "title": "Walk-around video",
    "family": "video",
    "video": true,
    "guide": "Walk slowly around the whole car in 20 to 30 seconds. Keep the car in the frame and hold the phone steady."
  },
  {
    "id": "video_coldstart",
    "section": "Short videos",
    "title": "Cold start video",
    "family": "video",
    "video": true,
    "guide": "Film with the bonnet open: start the engine when it is cold. Show the engine and, if you can, the exhaust at the back."
  },
  {
    "id": "video_dashboard",
    "section": "Short videos",
    "title": "Dashboard video",
    "family": "video",
    "video": true,
    "guide": "Switch the ignition on and film the whole dashboard and the odometer for about 10 seconds."
  },
  {
    "id": "plate",
    "section": "Boot and underneath",
    "title": "Chassis number plate (optional)",
    "family": "plate",
    "guide": "Close-up of the metal chassis or engine number plate. Do not photograph any papers."
  }
];

const SHOT_BY_ID = Object.fromEntries(SHOTS.map((s) => [s.id, s]));
const MAX_PHOTOS = 30;
const EXTRA_SHOT = { id: 'extra', section: 'Extra', title: 'Extra photo', family: 'any', guide: 'Any part of the car you want checked.' };

// A part group counts as "covered" when enough of its photos are clear (not marked retake).
const GROUPS = {
  body: { need: 3, shots: ['front', 'rear', 'left', 'right'] },
  engine: { need: 1, shots: ['engine', 'engine_oil'] },
  tyres: { need: 2, shots: ['tyre_fl', 'tyre_fr', 'tyre_rl', 'tyre_rr'] },
  interior: { need: 1, shots: ['interior', 'steering', 'rear_seats'] },
  dashboard: { need: 1, shots: ['dashboard', 'odometer'] },
};
const GROUP_NAMES = { body: 'the outside of the car (3 sides)', engine: 'the engine bay', tyres: 'the tyres (2 or more)', interior: 'the seats or steering wheel', dashboard: 'the dashboard or odometer' };

module.exports = { SHOTS, SHOT_BY_ID, EXTRA_SHOT, MAX_PHOTOS, GROUPS, GROUP_NAMES };
