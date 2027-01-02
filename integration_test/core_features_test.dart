// The features a release can't go out without: signing in, marking today's
// reading, starting a group, and the app opening on real content. Runs the
// real app pages on a device, with stand-ins for the account and the database.
//
// CI: .github/workflows/core-check.yml.
import 'core/group_plan.dart';
import 'core/invites.dart';
import 'core/opens.dart';
import 'core/sign_in.dart';
import 'core/support.dart';

void main() {
  setUpCoreCheck();
  signInTests();
  opensTests();
  invitesTests();
  groupPlanTests();
}
