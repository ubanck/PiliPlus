
import 'package:PiliPlus/grpc/bilibili/app/listener/v1.pb.dart'
    show PlaylistSource;
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/search.dart';
import 'package:PiliPlus/models/common/search/search_type.dart';
import 'package:PiliPlus/models/search/result.dart';
import 'package:PiliPlus/pages/audio/view.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

/// 只有“搜索 -> 听歌”的首页
class ListenPage extends StatefulWidget {
  const ListenPage({super.key});

  @override
  State<ListenPage> createState() => _ListenPageState();
}

class _ListenPageState extends State<ListenPage> {
  final _input = TextEditingController();
  final _list = <SearchVideoItemModel>[];
  String _keyword = '';
  int _page = 1;
  bool _loading = false;
  bool _end = false;
  bool _opening = false;
  // 新搜索时递增，用来丢弃旧请求的结果
  int _seq = 0;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _search(String text) {
    final keyword = text.trim();
    if (keyword.isEmpty) return;
    setState(() {
      _seq++;
      _keyword = keyword;
      _page = 1;
      _end = false;
      _loading = false;
      _list.clear();
    });
    _load();
  }

  Future<void> _load() async {
    if (_loading || _end || _keyword.isEmpty) return;
    final seq = _seq;
    setState(() => _loading = true);
    try {
      final res = await SearchHttp.searchByType<SearchVideoData>(
        searchType: SearchType.video,
        keyword: _keyword,
        page: _page,
        onSuccess: (_) {},
      );
      if (!mounted || seq != _seq) return;
      if (res case Success(:final response)) {
        final items = response.list;
        if (items == null || items.isEmpty) {
          _end = true;
        } else {
          _list.addAll(items);
          _page++;
        }
      } else {
        res.toast();
      }
    } catch (e) {
      SmartDialog.showToast('搜索失败：$e');
    } finally {
      if (mounted && seq == _seq) setState(() => _loading = false);
    }
  }

  Future<void> _play(SearchVideoItemModel item) async {
    final aid = item.aid;
    if (_opening || aid == null) return;
    _opening = true;
    try {
      final cid = await SearchHttp.ab2c(aid: aid, bvid: item.bvid);
      if (!mounted || cid == null) return;
      AudioPage.toAudioPage(
        itemType: 1,
        oid: aid,
        subId: [cid],
        from: PlaylistSource.UP_ARCHIVE,
      );
    } catch (e) {
      SmartDialog.showToast('打开失败：$e');
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _input,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: '搜索要听的内容',
            border: InputBorder.none,
          ),
          onSubmitted: _search,
        ),
        actions: [
          IconButton(
            tooltip: '搜索',
            icon: const Icon(Icons.search),
            onPressed: () => _search(_input.text),
          ),
          IconButton(
            tooltip: '登录',
            icon: const Icon(Icons.person_outline),
            onPressed: () => Get.toNamed('/loginPage'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView.builder(
          itemCount: _list.length + 1,
          itemBuilder: (context, index) {
            if (index == _list.length) return _footer();
            final item = _list[index];
            return ListTile(
              leading: const Icon(Icons.headphones_outlined),
              title: Text(
                item.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${item.owner.name ?? ''}  '
                '${DurationUtils.formatDuration(item.duration)}',
              ),
              onTap: () => _play(item),
            );
          },
        ),
      ),
    );
  }

  Widget _footer() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_keyword.isEmpty) return const SizedBox.shrink();
    if (_end) {
      return ListTile(title: Center(child: Text(_list.isEmpty ? '没有结果' : '没有更多了')));
    }
    return TextButton(onPressed: _load, child: const Text('加载更多'));
  }
}
