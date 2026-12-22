import CoreLocation

/// Reads one approximate position. The location is never followed over time.
final class LocationOnce: NSObject, CLLocationManagerDelegate {
  private let manager = CLLocationManager()
  private var completion: ((Result<CLLocationCoordinate2D, AlarmFailure>) -> Void)?

  func request(_ completion: @escaping (Result<CLLocationCoordinate2D, AlarmFailure>) -> Void) {
    guard self.completion == nil else { return completion(.failure(.system("Busy"))) }
    self.completion = completion
    manager.delegate = self
    manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
    proceed()
  }

  private func proceed() {
    switch manager.authorizationStatus {
    case .notDetermined: manager.requestWhenInUseAuthorization()
    case .authorizedAlways, .authorizedWhenInUse: manager.requestLocation()
    default: finish(.failure(.notAuthorized))
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    if completion != nil, manager.authorizationStatus != .notDetermined { proceed() }
  }

  func locationManager(_ manager: CLLocationManager, didUpdateLocations places: [CLLocation]) {
    if let place = places.last { finish(.success(place.coordinate)) }
  }

  func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
    finish(.failure(.system(error.localizedDescription)))
  }

  private func finish(_ result: Result<CLLocationCoordinate2D, AlarmFailure>) {
    completion?(result)
    completion = nil
  }
}
