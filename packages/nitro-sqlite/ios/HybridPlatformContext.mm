#include "hybridObjects/HybridPlatformContext.hpp"
#include "apple/SQLiteDirectoryConfig.hpp"
#import <Foundation/Foundation.h>
#import <TargetConditionals.h>
#include <stdexcept>

namespace margelo::nitro::nitrosqlite {
namespace {
  NSString* configuredLocation() {
    return detail::directorySetting([[NSBundle mainBundle] infoDictionary], @"NitroSQLite_DatabaseLocation",
                                    @"RNNitroSQLite_DatabaseLocation");
  }

  NSString* appGroup() {
    return detail::directorySetting([[NSBundle mainBundle] infoDictionary], @"NitroSQLite_AppGroup", @"RNNitroSQLite_AppGroup");
  }

  NSString* directory(NSSearchPathDirectory location) {
    NSError* error = nil;
    NSURL* url = [[NSFileManager defaultManager] URLForDirectory:location
                                                        inDomain:NSUserDomainMask
                                               appropriateForURL:nil
                                                          create:YES
                                                           error:&error];
    if (url == nil) {
      throw std::runtime_error(std::string("Cannot resolve SQLite directory: ") + error.localizedDescription.UTF8String);
    }
    return url.path;
  }

#if TARGET_OS_OSX
  // A Mac app outside the App Sandbox shares Documents and Application Support with every other app,
  // so databases go in an Application Support folder named after the bundle identifier.
  NSString* macOSDatabaseDirectory() {
    NSString* bundleIdentifier = [[NSBundle mainBundle] bundleIdentifier] ?: [[NSProcessInfo processInfo] processName];
    NSURL* url = [NSURL fileURLWithPath:directory(NSApplicationSupportDirectory) isDirectory:YES];
    url = [url URLByAppendingPathComponent:bundleIdentifier isDirectory:YES];
    NSError* error = nil;
    if (![[NSFileManager defaultManager] createDirectoryAtURL:url withIntermediateDirectories:YES attributes:nil error:&error]) {
      throw std::runtime_error(std::string("Cannot create SQLite directory: ") + error.localizedDescription.UTF8String);
    }
    return url.path;
  }
#endif
} // namespace

std::string HybridPlatformContext::getDatabaseDirectory() {
  @autoreleasepool {
    if (NSString* group = appGroup()) {
      NSURL* url = [[NSFileManager defaultManager] containerURLForSecurityApplicationGroupIdentifier:group];
      if (url == nil) {
        throw std::runtime_error(
            "Cannot resolve the SQLite app group. Check NitroSQLite_AppGroup or RNNitroSQLite_AppGroup and the app's entitlement.");
      }
      return url.path.UTF8String;
    }
#if TARGET_OS_OSX
    return macOSDatabaseDirectory().UTF8String;
#else
    NSString* location = configuredLocation();
    if (location != nil && ![location isEqualToString:@"Documents"] && ![location isEqualToString:@"ApplicationSupport"]) {
      throw std::runtime_error("NitroSQLite_DatabaseLocation or RNNitroSQLite_DatabaseLocation must be Documents or ApplicationSupport.");
    }
    return directory([location isEqualToString:@"ApplicationSupport"] ? NSApplicationSupportDirectory : NSDocumentDirectory).UTF8String;
#endif
  }
}

std::optional<std::string> HybridPlatformContext::getTemporaryDirectory() {
  return std::nullopt;
}

std::optional<std::string> HybridPlatformContext::getLegacyDatabaseDirectory() {
#if TARGET_OS_OSX
  return std::nullopt;
#else
  @autoreleasepool {
    if (appGroup() == nil && [configuredLocation() isEqualToString:@"ApplicationSupport"]) {
      return directory(NSDocumentDirectory).UTF8String;
    }
    return std::nullopt;
  }
#endif
}
} // namespace margelo::nitro::nitrosqlite
