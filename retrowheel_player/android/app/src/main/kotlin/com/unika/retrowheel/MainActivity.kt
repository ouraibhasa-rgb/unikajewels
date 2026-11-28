package com.unika.retrowheel

import com.ryanheise.audioservice.AudioServiceActivity

// AudioServiceActivity keeps the Flutter engine alive for background playback
// and lets lock-screen / notification controls reach the app.
class MainActivity : AudioServiceActivity()
