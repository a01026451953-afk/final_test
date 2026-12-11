import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:web/web.dart' as web;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';

class AppConfig {
  static const String tourApiKey = '08255e4a7faa9ff0a64db77d7c15f7b661f78ade570c59806690af625c023496';
}

@JS('renderKakaoMap')
external void _renderKakaoMapJS(String containerId, String placesJson);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.web);
  runApp(const TourWishlistApp());
}

class TourWishlistApp extends StatelessWidget {
  const TourWishlistApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '가고 싶은 여행지 보관함',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF006D77),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF6F9F9),
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (snapshot.hasData && snapshot.data != null) {
            return MainHomeScreen(user: snapshot.data!);
          }
          return const AuthScreen();
        },
      ),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _pwController = TextEditingController();
  bool _isLogin = true;
  bool _isLoading = false;
  String? _errorMessage;

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _pwController.text.trim();
    if (email.isEmpty || password.length < 6) {
      setState(() => _errorMessage = '이메일과 6자 이상의 비밀번호를 입력해주세요.');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (_isLogin) {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _errorMessage = e.message ?? '인증 오류가 발생했습니다.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.travel_explore, size: 48, color: Color(0xFF006D77)),
              const SizedBox(height: 12),
              Text(
                _isLogin ? '나만의 여행지 보관함 로그인' : '회원가입',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              const Text(
                '계정별로 찜한 여행지와 지도가 안전하게 분리 보관됩니다.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: '이메일',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _pwController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: '비밀번호 (6자 이상)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(_errorMessage!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _isLoading ? null : _submit,
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                child: _isLoading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(_isLogin ? '로그인' : '가입하고 시작하기'),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _isLogin = !_isLogin;
                  _errorMessage = null;
                }),
                child: Text(_isLogin ? '계정이 없으신가요? 회원가입' : '이미 계정이 있나요? 로그인'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TourPlace {
  final String contentId;
  final String title;
  final String addr;
  final String imageUrl;
  final double lat;
  final double lng;

  TourPlace({
    required this.contentId,
    required this.title,
    required this.addr,
    required this.imageUrl,
    required this.lat,
    required this.lng,
  });

  factory TourPlace.fromApiJson(Map<String, dynamic> json) {
    String rawImg = json['firstimage']?.toString() ?? '';
    if (rawImg.startsWith('http://')) {
      rawImg = rawImg.replaceFirst('http://', 'https://');
    }
    return TourPlace(
      contentId: json['contentid']?.toString() ?? '',
      title: json['title']?.toString() ?? '이름 없음',
      addr: json['addr1']?.toString() ?? '주소 정보 없음',
      imageUrl: rawImg,
      lat: double.tryParse(json['mapy']?.toString() ?? '') ?? 0.0,
      lng: double.tryParse(json['mapx']?.toString() ?? '') ?? 0.0,
    );
  }

  factory TourPlace.fromFirestore(Map<String, dynamic> data) {
    return TourPlace(
      contentId: data['contentId'] ?? '',
      title: data['title'] ?? '',
      addr: data['addr'] ?? '',
      imageUrl: data['imageUrl'] ?? '',
      lat: (data['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (data['lng'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Map<String, dynamic> toMap() => {
        'contentId': contentId,
        'title': title,
        'addr': addr,
        'imageUrl': imageUrl,
        'lat': lat,
        'lng': lng,
        'savedAt': FieldValue.serverTimestamp(),
      };
}

class MainHomeScreen extends StatefulWidget {
  final User user;
  const MainHomeScreen({super.key, required this.user});

  @override
  State<MainHomeScreen> createState() => _MainHomeScreenState();
}

class _MainHomeScreenState extends State<MainHomeScreen> {
  int _currentTab = 0;

  final Map<String, String> _areaCodes = {
    '서울': '1',
    '인천': '2',
    '대전': '3',
    '대구': '4',
    '광주': '5',
    '부산': '6',
    '울산': '7',
    '세종': '8',
    '경기도': '31',
    '강원도': '32',
    '충청북도': '33',
    '충청남도': '34',
    '경상북도': '35',
    '경상남도': '36',
    '전북특별자치도': '37',
    '전라남도': '38',
    '제주도': '39',
  };

  String _selectedAreaName = '서울';
  List<TourPlace> _apiPlaces = [];
  bool _isFetching = false;
  String? _apiError;

  CollectionReference<Map<String, dynamic>> get _userWishlistRef =>
      FirebaseFirestore.instance.collection('users').doc(widget.user.uid).collection('wishlist');

  @override
  void initState() {
    super.initState();
    _fetchTourPlaces();
  }

  Future<void> _fetchTourPlaces() async {
    setState(() {
      _isFetching = true;
      _apiError = null;
    });

    final areaCode = _areaCodes[_selectedAreaName] ?? '1';
    final url = Uri.parse(
      'https://apis.data.go.kr/B551011/KorService2/areaBasedList2'
      '?serviceKey=${AppConfig.tourApiKey}'
      '&numOfRows=20'
      '&pageNo=1'
      '&MobileOS=ETC'
      '&MobileApp=TourWishlistApp'
      '&_type=json'
      '&arrange=Q'
      '&areaCode=$areaCode',
    );

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        final items = decoded['response']?['body']?['items']?['item'];

        if (items is List) {
          final parsed = items
              .map((e) => TourPlace.fromApiJson(e as Map<String, dynamic>))
              .where((p) => p.lat != 0.0 && p.lng != 0.0)
              .toList();
          setState(() => _apiPlaces = parsed);
        } else {
          setState(() => _apiPlaces = []);
        }
      } else {
        setState(() => _apiError = 'API 응답 오류 (상태 코드: ${response.statusCode})');
      }
    } catch (e) {
      setState(() => _apiError = '데이터를 불러오는 중 오류가 발생했습니다: $e');
    } finally {
      if (mounted) setState(() => _isFetching = false);
    }
  }

  Future<void> _toggleWishlist(TourPlace place, bool currentlyLiked) async {
    final docRef = _userWishlistRef.doc(place.contentId);
    if (currentlyLiked) {
      await docRef.delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('[${place.title}] 찜 목록에서 삭제되었습니다.'), duration: const Duration(seconds: 1)),
        );
      }
    } else {
      await docRef.set(place.toMap());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('[${place.title}] 내 보관함에 저장되었습니다!'), duration: const Duration(seconds: 1)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('가고 싶은 여행지 보관함', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: Text(widget.user.email ?? '', style: const TextStyle(fontSize: 13, color: Colors.black54)),
            ),
          ),
          IconButton(
            tooltip: '로그아웃',
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _userWishlistRef.orderBy('savedAt', descending: true).snapshots(),
        builder: (context, snapshot) {
          final savedDocs = snapshot.data?.docs ?? [];
          final savedPlaces = savedDocs.map((d) => TourPlace.fromFirestore(d.data())).toList();
          final savedIds = savedPlaces.map((p) => p.contentId).toSet();

          return IndexedStack(
            index: _currentTab,
            children: [
              _buildExploreTab(savedIds),
              _buildWishlistTab(savedPlaces),
            ],
          );
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentTab,
        onDestinationSelected: (idx) => setState(() => _currentTab = idx),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: '지역별 관광지 탐색'),
          NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: '내 여행지 보관함'),
        ],
      ),
    );
  }

  Widget _buildExploreTab(Set<String> savedIds) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: Colors.white,
          child: Row(
            children: [
              const Icon(Icons.location_on, color: Color(0xFF006D77)),
              const SizedBox(width: 8),
              const Text('지역 선택:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              const SizedBox(width: 12),
              DropdownButton<String>(
                value: _selectedAreaName,
                items: _areaCodes.keys.map((area) {
                  return DropdownMenuItem(value: area, child: Text(area));
                }).toList(),
                onChanged: (val) {
                  if (val != null && val != _selectedAreaName) {
                    setState(() => _selectedAreaName = val);
                    _fetchTourPlaces();
                  }
                },
              ),
              const Spacer(),
              Text('검색 결과 ${_apiPlaces.length}건', style: const TextStyle(color: Colors.grey, fontSize: 13)),
            ],
          ),
        ),
        SizedBox(
          height: 280,
          width: double.infinity,
          child: KakaoMapWidget(
            viewId: 'explore-map-${_selectedAreaName}-${_apiPlaces.length}',
            places: _apiPlaces,
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _isFetching
              ? const Center(child: CircularProgressIndicator())
              : _apiError != null
                  ? Center(child: Text(_apiError!, style: const TextStyle(color: Colors.red)))
                  : _apiPlaces.isEmpty
                      ? const Center(child: Text('해당 지역의 관광 정보가 없습니다.'))
                      : _buildPlaceGridView(_apiPlaces, savedIds),
        ),
      ],
    );
  }

  Widget _buildWishlistTab(List<TourPlace> savedPlaces) {
    final savedIds = savedPlaces.map((p) => p.contentId).toSet();
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: Colors.white,
          child: Text(
            '${widget.user.email} 님이 찜한 여행지 (${savedPlaces.length}곳)',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
        ),
        SizedBox(
          height: 280,
          width: double.infinity,
          child: KakaoMapWidget(
            viewId: 'wishlist-map-${savedPlaces.length}-${savedIds.join("_")}',
            places: savedPlaces,
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: savedPlaces.isEmpty
              ? const Center(child: Text('아직 찜한 여행지가 없습니다.\n탐색 탭에서 하트를 눌러 추가해보세요!', textAlign: TextAlign.center))
              : _buildPlaceGridView(savedPlaces, savedIds),
        ),
      ],
    );
  }

  Widget _buildPlaceGridView(List<TourPlace> places, Set<String> savedIds) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 340,
        mainAxisExtent: 260,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: places.length,
      itemBuilder: (context, index) {
        final place = places[index];
        final isLiked = savedIds.contains(place.contentId);

        return Card(
          clipBehavior: Clip.antiAlias,
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: InkWell(
            onTap: () => _toggleWishlist(place, isLiked),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    SizedBox(
                      height: 150,
                      width: double.infinity,
                      child: place.imageUrl.isNotEmpty
                          ? Image.network(
                              place.imageUrl,
                              fit: BoxFit.cover,
                              webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                              errorBuilder: (_, __, ___) => _noImagePlaceholder(),
                            )
                          : _noImagePlaceholder(),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: CircleAvatar(
                        backgroundColor: Colors.white.withValues(alpha: 0.9),
                        child: IconButton(
                          icon: Icon(
                            isLiked ? Icons.favorite : Icons.favorite_border,
                            color: isLiked ? Colors.red : Colors.grey[700],
                          ),
                          onPressed: () => _toggleWishlist(place, isLiked),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        place.addr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '좌표: ${place.lat.toStringAsFixed(4)}, ${place.lng.toStringAsFixed(4)}',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF006D77)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _noImagePlaceholder() {
    return Container(
      color: Colors.grey[200],
      child: const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image_not_supported, color: Colors.grey, size: 32),
            SizedBox(height: 4),
            Text('이미지 없음', style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}

class KakaoMapWidget extends StatefulWidget {
  final String viewId;
  final List<TourPlace> places;

  const KakaoMapWidget({
    super.key,
    required this.viewId,
    required this.places,
  });

  @override
  State<KakaoMapWidget> createState() => _KakaoMapWidgetState();
}

class _KakaoMapWidgetState extends State<KakaoMapWidget> {
  @override
  void initState() {
    super.initState();
    _registerView();
  }

  @override
  void didUpdateWidget(covariant KakaoMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewId != widget.viewId) {
      _registerView();
    }
  }

  void _registerView() {
    final containerId = 'kakao-map-div-${widget.viewId.hashCode}';

    ui_web.platformViewRegistry.registerViewFactory(widget.viewId, (int id) {
      final div = web.HTMLDivElement();
      div.id = containerId;
      div.style.width = '100%';
      div.style.height = '100%';

      Future.delayed(const Duration(milliseconds: 150), () {
        final payload = jsonEncode(
          widget.places
              .map((p) => {
                    'title': p.title,
                    'lat': p.lat,
                    'lng': p.lng,
                  })
              .toList(),
        );
        _renderKakaoMapJS(containerId, payload);
      });

      return div;
    });
  }

  @override
  Widget build(BuildContext context) {
    return HtmlElementView(key: ValueKey(widget.viewId), viewType: widget.viewId);
  }
}