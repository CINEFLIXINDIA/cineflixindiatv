import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/services.dart';
import 'package:nb_utils/nb_utils.dart';
import '../../../utils/constants.dart';
import '../../../configs.dart';
import '../../subscription/model/subscription_plan_model.dart';
import '../model/login_response.dart';

//region FIREBASE AUTH
final FirebaseAuth auth = FirebaseAuth.instance;
//endregion

class GoogleSignInAuthService {
  // serverClientId must be the Web client ID (OAuth client_type:3)
  static const String _serverClientId =
      '985932986080-9tirhut7ir6mp200c23tgn48b74auj75.apps.googleusercontent.com';
  static bool _initialized = false;

  static Future<UserData> signInWithGoogle() async {
    // Honor runtime feature flag
    if (!ENABLE_GOOGLE_SIGN_IN) {
      throw PlatformException(
        code: 'google_sign_in_disabled',
        message: 'Google Sign-In has been disabled',
      );
    }

    if (!_initialized) {
      await GoogleSignIn.instance.initialize(serverClientId: _serverClientId);
      _initialized = true;
    }

    final GoogleSignInAccount googleSignInAccount = await GoogleSignIn.instance
        .authenticate(scopeHint: ['email', 'profile']);
    // collect authentication tokens and serverAuthCode (required for server-side exchange)
    final GoogleSignInAuthentication googleSignInAuthentication =
        googleSignInAccount.authentication;

    // Try to obtain an access token for the requested scopes
    final GoogleSignInClientAuthorization? clientAuth =
        await googleSignInAccount.authorizationClient
            .authorizationForScopes(['email', 'profile']);
    final String? accessToken = clientAuth?.accessToken;

    // Try to obtain server auth code if needed for backend exchange
    final GoogleSignInServerAuthorization? serverAuth =
        await googleSignInAccount.authorizationClient
            .authorizeServer(['email', 'profile']);
    final String? serverAuthCode = serverAuth?.serverAuthCode;

    // Diagnostics: log tokens and serverAuthCode for debugging Streamit flow
    log('GoogleSignIn - account: ${googleSignInAccount.email}');
    log('GoogleSignIn - idToken: ${googleSignInAuthentication.idToken}');
    log('GoogleSignIn - accessToken: $accessToken');
    log('GoogleSignIn - serverAuthCode: $serverAuthCode');

    final AuthCredential credential = GoogleAuthProvider.credential(
      accessToken: accessToken,
      idToken: googleSignInAuthentication.idToken,
    );

    final UserCredential authResult =
        await auth.signInWithCredential(credential);
    final User user = authResult.user!;
    assert(!user.isAnonymous);

    final User currentUser = auth.currentUser!;
    assert(user.uid == currentUser.uid);

    log('CURRENTUSER: $currentUser');

    await GoogleSignIn.instance.signOut();

    String firstName = '';
    String lastName = '';
    if (currentUser.displayName.validate().split(' ').isNotEmpty) {
      firstName = currentUser.displayName.splitBefore(' ');
    }
    if (currentUser.displayName.validate().split(' ').length >= 2) {
      lastName = currentUser.displayName.splitAfter(' ');
    }

    /// Create a temporary request to send
    UserData tempUserData = UserData(planDetails: SubscriptionPlanModel())
      ..mobile = currentUser.phoneNumber.validate()
      ..email = currentUser.email.validate()
      ..firstName = firstName.validate()
      ..lastName = lastName.validate()
      ..profileImage = currentUser.photoURL.validate()
      ..loginType = LoginTypeConst.LOGIN_TYPE_GOOGLE
      ..fullName = currentUser.displayName.validate();

    return tempUserData;
  }
}
